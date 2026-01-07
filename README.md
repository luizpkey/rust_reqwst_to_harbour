# Ponte FFI Segura: Rust ? Harbour Project

Esta biblioteca implementa uma ponte FFI (Foreign Function Interface) robusta e segura entre Rust e Harbour Project, permitindo utilizar a biblioteca `reqwest` para requisições HTTP a partir do Harbour.

## ?? Características

? **Segurança contra Panics**: Todos os pontos de entrada FFI utilizam `std::panic::catch_unwind` para capturar panics e evitar propagação para o Harbour
? **Gerenciamento de Memória**: Utilização de `CString` com liberação explícita para evitar vazamentos
? **Bridge Async-to-Sync**: Runtime Tokio compartilhado usando `block_on` para expor funções síncronas
? **Tratamento de Erros**: Retorno de strings com prefixo "ERROR:" para fácil identificação de falhas
? **Thread-Safe**: Runtime Tokio inicializado uma única vez usando `std::sync::Once`

## ?? Estrutura do Projeto

```
/usr/comparta/sg/
??? main.prg              # Código Harbour com wrappers FFI
??? README.md             # Esta documentação
??? build.sh              # Script de build
??? src_rust/
    ??? Cargo.toml        # Configuração do projeto Rust
    ??? src/
        ??? lib.rs        # Implementação FFI em Rust
```

## ?? Instalação e Build

### Pré-requisitos

- **Rust** (1.70+): `curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh`
- **Harbour Compiler**: Instalado e configurado no PATH
- **GCC/Clang**: Para compilação C

### Build da Biblioteca Rust

```bash
cd /usr/comparta/sg/src_rust
cargo build --release
```

A biblioteca compilada estará em:
- Linux: `target/release/libcomparta_http.so`
- macOS: `target/release/libcomparta_http.dylib`
- Windows: `target/release/comparta_http.dll`

### Compilação do Harbour

```bash
# Adapte os paths conforme sua instalação do Harbour
hbmk2 main.prg -Lsrc_rust/target/release -lcomparta_http
```

## ?? API Reference

### `RUST_HTTP_GET(cUrl) ? cResponse`

Realiza uma requisição HTTP GET.

**Parâmetros:**
- `cUrl` (String): URL completa (deve começar com http:// ou https://)

**Retorno:**
- String com o corpo da resposta ou mensagem de erro começando com "ERROR:"

**Exemplo:**
```harbour
cUrl := "https://api.github.com/users/octocat"
cResponse := RUST_HTTP_GET(cUrl)

IF Left(cResponse, 6) != "ERROR:"
   ? "Sucesso:", cResponse
ELSE
   ? "Erro:", cResponse
ENDIF
```

---

### `RUST_HTTP_POST(cUrl, cJsonPayload) ? cResponse`

Realiza uma requisição HTTP POST com payload JSON.

**Parâmetros:**
- `cUrl` (String): URL completa
- `cJsonPayload` (String): Dados JSON a serem enviados

**Retorno:**
- String com o corpo da resposta ou mensagem de erro

**Exemplo:**
```harbour
cUrl := "https://httpbin.org/post"
cJson := '{"name":"João Silva","email":"joao@example.com"}'
cResponse := RUST_HTTP_POST(cUrl, cJson)
? cResponse
```

---

### `RUST_URL_VALID(cUrl) ? nValid`

Valida o formato básico de uma URL.

**Parâmetros:**
- `cUrl` (String): URL a ser validada

**Retorno:**
- `1` se a URL é válida
- `0` se a URL é inválida

**Exemplo:**
```harbour
IF RUST_URL_VALID("https://example.com") == 1
   ? "URL válida"
ELSE
   ? "URL inválida"
ENDIF
```

---

### `RUST_VERSION() ? cVersion`

Retorna a versão da biblioteca Rust.

**Retorno:**
- String com a versão (ex: "comparta_http v0.1.0")

**Exemplo:**
```harbour
? "Biblioteca:", RUST_VERSION()
```

## ?? Aspectos de Segurança

### 1. Proteção contra Panics

Todas as funções FFI utilizam `catch_unwind` para capturar panics:

```rust
catch_panic!({
    // Código que pode gerar panic
})
```

Se um panic ocorrer, a função retorna uma mensagem de erro ou ponteiro nulo, **nunca propagando o panic para o Harbour**.

### 2. Gerenciamento de Memória

**CRÍTICO**: Strings retornadas pelo Rust são alocadas no heap e **DEVEM** ser liberadas:

```harbour
cResponse := RUST_HTTP_GET(cUrl)
// ... usar cResponse ...
// NÃO é necessário liberar manualmente - o wrapper já faz isso
```

O wrapper C em `main.prg` cuida automaticamente da liberação usando `rust_free_string()`.

### 3. Validação de Ponteiros

Todos os ponteiros recebidos são validados antes do uso:

```rust
if url_ptr.is_null() {
    return CString::new("ERROR: URL pointer is null")
        .unwrap_or_else(|_| CString::new("ERROR").unwrap())
        .into_raw();
}
```

### 4. Runtime Tokio Compartilhado

O runtime é inicializado uma única vez e reutilizado:

```rust
static INIT: Once = Once::new();
static mut RUNTIME: Option<Runtime> = None;

fn get_runtime() -> &'static Runtime {
    unsafe {
        INIT.call_once(|| {
            RUNTIME = Some(Runtime::new().expect("Failed to create Tokio runtime"));
        });
        RUNTIME.as_ref().unwrap()
    }
}
```

## ?? Testes

### Testes Rust

```bash
cd src_rust
cargo test
```

### Programa de Teste Harbour

Execute o exemplo no `main.prg` (descomente a procedure `Main()`):

```bash
hbmk2 main.prg -Lsrc_rust/target/release -lcomparta_http
./main
```

## ?? Tratamento de Erros

Todas as respostas de erro começam com o prefixo `"ERROR:"`:

```harbour
cResponse := RUST_HTTP_GET(cUrl)

IF Left(cResponse, 6) == "ERROR:"
   ? "Falha na requisição:", cResponse
   // Exemplo: "ERROR: HTTP request failed: connection timeout"
ELSE
   ? "Sucesso:", cResponse
ENDIF
```

### Tipos de Erros Comuns

| Erro | Causa |
|------|-------|
| `ERROR: URL pointer is null` | Ponteiro nulo passado |
| `ERROR: Invalid UTF-8 in URL` | URL contém bytes inválidos |
| `ERROR: HTTP status 404` | Recurso não encontrado |
| `ERROR: HTTP request failed: connection timeout` | Timeout de conexão |
| `PANIC: Unhandled panic in Rust FFI` | Panic não capturado (muito raro) |

## ?? Performance

- **Runtime Compartilhado**: O runtime Tokio é criado uma única vez, evitando overhead de inicialização
- **Compilação Otimizada**: Build release com LTO (Link-Time Optimization)
- **Thread-Safe**: Múltiplas threads Harbour podem chamar as funções simultaneamente

## ?? Configuração Avançada

### Timeout de Requisições

Para adicionar timeout, modifique o código Rust:

```rust
let client = reqwest::Client::builder()
    .timeout(std::time::Duration::from_secs(30))
    .build()
    .unwrap();
```

### Proxy

```rust
let proxy = reqwest::Proxy::http("http://proxy.example.com:8080").unwrap();
let client = reqwest::Client::builder()
    .proxy(proxy)
    .build()
    .unwrap();
```

## ?? Licença

Este código é fornecido como exemplo educacional. Adapte conforme necessário para seu projeto.

## ?? Contribuições

Melhorias sugeridas:
- [ ] Adicionar suporte a headers customizados
- [ ] Implementar requisições PUT/PATCH/DELETE
- [ ] Adicionar suporte a autenticação (Basic, Bearer)
- [ ] Pool de conexões HTTP
- [ ] Logging configurável

## ?? Referências

- [The Rust FFI Omnibus](http://jakegoulding.com/rust-ffi-omnibus/)
- [Harbour Project Documentation](https://harbour.github.io/)
- [reqwest Documentation](https://docs.rs/reqwest/)
- [Tokio Documentation](https://tokio.rs/)
