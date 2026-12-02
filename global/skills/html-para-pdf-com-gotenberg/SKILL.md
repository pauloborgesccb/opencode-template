---
name: html-para-pdf-com-gotenberg
description: "Sobe o Gotenberg como serviço próprio em Kubernetes e consome ele de uma API Node/NestJS ou Java/Spring para converter HTML em PDF. Use ao implementar certificado, boleto, contrato, relatório, comprovante, nota ou qualquer PDF gerado pelo servidor, ao trocar Puppeteer, wkhtmltopdf, iText, JasperReports ou PDFKit por conversão de HTML, e ao investigar Gotenberg devolvendo 400, PDF saindo em Letter em vez de A4, imagem ou fonte que não aparece no PDF, timeout na geração ou 503 na prévia."
---

# HTML para PDF com Gotenberg

Escrito a partir de uma implantação real: certificado de curso gerado pela plataforma, com prévia no painel administrativo e download pela aluna. O desenho é simples de descrever e tem cinco armadilhas que só aparecem depois de subir.

O princípio: **o PDF é um HTML renderizado por um Chromium que não tem acesso a nada**. Quem escreve o template usa HTML e CSS que já conhece. Quem opera não precisa de navegador headless dentro da imagem da API.

## Por que serviço separado, e não Puppeteer na API

Puppeteer dentro da API traz o Chromium para dentro da imagem: build grande, dependências de sistema que quebram a cada atualização de base, e um navegador rodando no mesmo pod que atende requisição HTTP. Conversão de PDF é picos de CPU e memória; dividir o pod com a API faz a API engasgar junto.

O Gotenberg é esse navegador do lado de fora, com API HTTP na frente. A API manda HTML, recebe bytes.

## Subir o serviço

Repositório próprio, só CI e manifesto. Nada de código.

```dockerfile
# Variante chromium: traz só o navegador, que é o que converte HTML em PDF.
# A imagem cheia carrega LibreOffice e PDFengines, que não serão usados.
FROM gotenberg/gotenberg:9.11.0-chromium

EXPOSE 3000
```

Deployment, com os argumentos que importam:

```yaml
args:
  - gotenberg
  - --api-port=3000
  - --api-timeout=60s
  # O Chromium busca o que o HTML referenciar. Sem esta negativa, um HTML com
  # <img src="http://10.0.0.1/..."> faria o pod ler a rede interna do cluster e
  # devolver o resultado desenhado no PDF.
  - --chromium-deny-list=.*
resources:
  requests:
    memory: "512Mi"   # cada conversão abre uma aba; Chromium pede mais que um serviço comum
    cpu: "200m"
readinessProbe:
  httpGet: { path: /health, port: 3000 }
livenessProbe:
  httpGet: { path: /health, port: 3000 }
```

Service `ClusterIP`, **sem ingress**. Um conversor de HTML em PDF exposto na internet é um pedido de SSRF e de queima de CPU por conta alheia. A API fala com ele em `http://gotenberg.<namespace>.svc.cluster.local:3000`.

Memória por ambiente: 512Mi em dev, 768Mi em homologação, 1Gi em produção. Chromium sob OOM não dá erro de aplicação: o pod morre no meio da conversão e o cliente vê timeout.

## As cinco armadilhas

### 1. O campo do multipart é identificado pelo nome do arquivo

Esta é a que custa mais tempo, porque o erro é só `400`. O Gotenberg não olha a chave do campo: ele olha o **filename** de cada parte e procura por `index.html`. Mandar o HTML com filename `certificado.html`, ou sem filename, devolve 400 sem dizer o motivo.

Em Node, `FormData.append` só define filename no terceiro argumento:

```ts
form.append('index.html', new Blob([html], { type: 'text/html' }), 'index.html');
//                                                                 ^ este é o que conta
```

Em Java, o Spring tira o filename de `Resource#getFilename()`, então um `ByteArrayResource` cru vai sem filename:

```java
corpo.add("index.html", new ByteArrayResource(html.getBytes(StandardCharsets.UTF_8)) {
    @Override public String getFilename() { return "index.html"; }  // sem isto, 400
});
```

### 2. Sem `preferCssPageSize` o PDF sai em Letter

O template declara `@page { size: A4 landscape }` e o Gotenberg ignora, porque o padrão dele é o tamanho dos próprios parâmetros, não o do CSS. Mande o campo e o `@page` passa a valer:

```
preferCssPageSize = true
```

Sem isto o layout fica certo na tela e cortado no papel, o que só aparece quando alguém imprime.

### 3. O HTML tem que ser autocontido

Consequência direta do `--chromium-deny-list=.*`: imagem, fonte e CSS externos **não carregam e não dão erro**. O PDF sai com o espaço em branco e a fonte substituída pela padrão do sistema.

Logo, no template: CSS inline ou em `<style>`, imagens em `data:image/png;base64,...`, fontes em `@font-face` com `src: url(data:font/woff2;base64,...)`. Nada de CDN, nada de `/assets/logo.png`, nada de Google Fonts.

Vale a pena montar o template com as imagens já embutidas na build, não concatenar base64 em tempo de requisição para cada PDF.

### 4. O timeout do cliente tem que ser menor que o do serviço

Com `--api-timeout=60s` no serviço e cliente sem timeout, uma conversão travada pendura a requisição da API até o timeout do proxy. Fixe o cliente em metade: **30s no cliente, 60s no serviço**. Assim o cliente desiste primeiro, com erro próprio, e o serviço nunca é a parte que decide.

### 5. Status 200 não garante PDF

Uma resposta de erro intermediada por proxy pode voltar 200 com corpo HTML. Valide em três camadas, nesta ordem, e trate qualquer uma como falha:

1. `response.ok` / status 2xx
2. `content-type` contendo `application/pdf`
3. os primeiros cinco bytes do corpo serem `%PDF-`

A terceira é a que pega o caso real: gravar um "PDF" de 2KB de HTML no storage e descobrir semanas depois, quando alguém tenta abrir.

## Consumo em NestJS

Um provider só, com a configuração lida **uma vez na construção**. Variável de ambiente não muda com o processo de pé, e avisar de variável faltando dentro do método repete o mesmo aviso em toda requisição, afogando o log justo quando ele é lido.

```ts
const GOTENBERG_URL_PADRAO = 'http://localhost:3002';
const TIMEOUT_MS_PADRAO = 30000;
const ASSINATURA_PDF = '%PDF-';

@Injectable()
export class GeradorPdfService {
  private readonly url: string;
  private readonly timeoutMs: number;

  constructor(configService: ConfigService) {
    const bruto = configService.get<string>('GOTENBERG_URL');
    if (!bruto?.trim()) {
      // Sem o aviso, nada no log distingue "variável esquecida" de "serviço fora do ar":
      // os dois viram o mesmo 503 "tente novamente" que nunca resolve.
      logWarning('GOTENBERG_URL ausente; usando o padrão', { padrao: GOTENBERG_URL_PADRAO });
    }
    this.url = `${bruto?.trim() || GOTENBERG_URL_PADRAO}/forms/chromium/convert/html`;
    this.timeoutMs = TIMEOUT_MS_PADRAO;
  }

  async gerarDeHtml(html: string, nomeArquivo: string): Promise<Buffer> {
    const form = new FormData();
    form.append('index.html', new Blob([html], { type: 'text/html' }), 'index.html');
    form.append('preferCssPageSize', 'true');

    const nomeSeguro = nomeArquivo.replace(/\.pdf$/i, '').replace(/[^A-Za-z0-9._-]/g, '_');

    try {
      const resposta = await fetch(this.url, {
        method: 'POST',
        body: form,
        headers: nomeSeguro ? { 'Gotenberg-Output-Filename': nomeSeguro } : {},
        signal: AbortSignal.timeout(this.timeoutMs),
      });

      if (!resposta.ok) throw new Error(`Gotenberg respondeu ${resposta.status}`);

      const tipo = resposta.headers.get('content-type') ?? '';
      if (!tipo.toLowerCase().includes('application/pdf')) {
        throw new Error(`content-type inesperado: ${tipo}`);
      }

      const pdf = Buffer.from(await resposta.arrayBuffer());
      if (pdf.subarray(0, 5).toString('latin1') !== ASSINATURA_PDF) {
        throw new Error('Corpo da resposta não é um PDF');
      }
      return pdf;
    } catch (erro) {
      logError('Falha ao converter HTML em PDF', { erro: String(erro) });
      throw new ServiceUnavailableException('Não foi possível gerar o PDF agora. Tente novamente em instantes.');
    }
  }
}
```

Note o que a interface **não** expõe: `gerarDeHtml(html, nome)` não menciona Gotenberg. O motor pode ser trocado sem tocar em quem chama. O nome do arquivo passa pelo header `Gotenberg-Output-Filename`, sanitizado, porque header com caractere fora de ASCII quebra a requisição.

## Consumo em Java/Spring

```java
@Bean
RestClient gotenbergClient(RestClient.Builder builder,
                           @Value("${gotenberg.url}") String url) {
    var settings = ClientHttpRequestFactorySettings.defaults()
        .withConnectTimeout(Duration.ofSeconds(5))
        .withReadTimeout(Duration.ofSeconds(30));   // metade do --api-timeout=60s
    return builder.baseUrl(url)
        .requestFactory(ClientHttpRequestFactoryBuilder.jdk().build(settings))
        .build();
}
```

```java
public byte[] gerarDeHtml(String html) {
    var corpo = new LinkedMultiValueMap<String, Object>();
    corpo.add("index.html", new ByteArrayResource(html.getBytes(StandardCharsets.UTF_8)) {
        @Override public String getFilename() { return "index.html"; }
    });
    corpo.add("preferCssPageSize", "true");

    ResponseEntity<byte[]> resposta = gotenbergClient.post()
        .uri("/forms/chromium/convert/html")
        .contentType(MediaType.MULTIPART_FORM_DATA)
        .body(corpo)
        .retrieve()
        .toEntity(byte[].class);

    byte[] pdf = resposta.getBody();
    MediaType tipo = resposta.getHeaders().getContentType();

    if (pdf == null || pdf.length < 5
        || tipo == null || !MediaType.APPLICATION_PDF.isCompatibleWith(tipo)
        || !new String(pdf, 0, 5, StandardCharsets.ISO_8859_1).equals("%PDF-")) {
        throw new PdfIndisponivelException();
    }
    return pdf;
}
```

`ClientHttpRequestFactoryBuilder` existe a partir do Spring Boot 3.4. Em versões anteriores, configure os timeouts no `ClientHttpRequestFactory` que você já usa; o ponto que não muda é **ter** timeout de leitura.

## Variáveis de ambiente

```bash
# Em cluster o valor é o DNS interno, sem ingress:
# http://gotenberg.<namespace>.svc.cluster.local:3000
GOTENBERG_URL=http://localhost:3002
GOTENBERG_TIMEOUT_MS=30000
```

Local, para desenvolver: `docker run --rm -p 3002:3000 gotenberg/gotenberg:9.11.0-chromium`. Sem a flag de deny list, para o template externo ainda carregar durante o desenvolvimento, **sabendo que em cluster não vai carregar**. Se o PDF só quebra em dev remoto, essa diferença é a primeira suspeita.

## Verificar a conversão

```bash
kubectl -n dev port-forward svc/gotenberg 3000:3000
curl -X POST http://localhost:3000/forms/chromium/convert/html \
  --form 'files=@"index.html"' \
  --form 'preferCssPageSize=true' \
  -o saida.pdf
```

`curl --form 'files=@index.html'` funciona porque o `@` já define o filename como `index.html`: é por isso que o teste manual passa e o código falha com 400. Não conclua da passagem no curl que o cliente está certo.

## Antes de dizer que está pronto

- O template renderiza **sem rede**: teste com a deny list ligada, não só em local.
- O PDF abre, e tem mais de um punhado de KB. Abra de verdade, não confie no status.
- `@page` do CSS está sendo respeitado: confira o tamanho do papel no leitor.
- O timeout do cliente é menor que o `--api-timeout`.
- Não existe ingress apontando para o serviço.
- Falha de conversão devolve erro de indisponibilidade com mensagem para a pessoa, e o motivo técnico fica no log.
- Se o PDF é persistido em storage, a falha de persistência não deixa objeto órfão nem registro apontando para arquivo que não existe.
