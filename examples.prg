/* =====================================================================
   EXEMPLOS AVANÇADOS - Ponte FFI Rust <-> Harbour

   Casos de uso práticos da biblioteca comparta_http
   ===================================================================== */

#include "hbapi.h"

// ======================================================================
// Exemplo 1: Consulta API REST com tratamento de JSON
// ======================================================================

PROCEDURE Example_GitHubAPI()
   LOCAL cUrl, cResponse, cJson
   LOCAL cUser := "torvalds"

   ? "======================================"
   ? "Exemplo 1: GitHub API"
   ? "======================================"
   ? ""

   // Validar URL antes de fazer requisição
   cUrl := "https://api.github.com/users/" + cUser

   IF RUST_URL_VALID(cUrl) != 1
      ? "URL inválida!"
      RETURN
   ENDIF

   ? "Consultando usuário:", cUser
   ? "URL:", cUrl
   ? ""

   cResponse := RUST_HTTP_GET(cUrl)

   IF Left(cResponse, 6) != "ERROR:"
      ? "Resposta recebida com sucesso!"
      ? "Tamanho:", Len(cResponse), "bytes"
      ? ""
      ? "Dados do usuário:"
      ? cResponse
   ELSE
      ? "Erro na requisição:", cResponse
   ENDIF

   ? ""
   RETURN

// ======================================================================
// Exemplo 2: Envio de dados via POST
// ======================================================================

PROCEDURE Example_PostData()
   LOCAL cUrl, cJson, cResponse

   ? "======================================"
   ? "Exemplo 2: HTTP POST com JSON"
   ? "======================================"
   ? ""

   // Endpoint de teste que retorna os dados enviados
   cUrl := "https://httpbin.org/post"

   // Constrói JSON com dados
   cJson := '{'
   cJson += '"name":"João Silva",'
   cJson += '"email":"joao.silva@example.com",'
   cJson += '"age":35,'
   cJson += '"active":true,'
   cJson += '"tags":["rust","harbour","ffi"]'
   cJson += '}'

   ? "Enviando dados para:", cUrl
   ? "Payload JSON:", cJson
   ? ""

   cResponse := RUST_HTTP_POST(cUrl, cJson)

   IF Left(cResponse, 6) != "ERROR:"
      ? "POST realizado com sucesso!"
      ? "Resposta do servidor:"
      ? cResponse
   ELSE
      ? "Erro no POST:", cResponse
   ENDIF

   ? ""
   RETURN

// ======================================================================
// Exemplo 3: Requisições múltiplas com validação
// ======================================================================

PROCEDURE Example_MultipleRequests()
   LOCAL aUrls := {}, i, cResponse, nSuccess := 0, nFailed := 0

   ? "======================================"
   ? "Exemplo 3: Múltiplas Requisições"
   ? "======================================"
   ? ""

   // Lista de URLs para testar
   AAdd(aUrls, "https://api.github.com/zen")
   AAdd(aUrls, "https://httpbin.org/user-agent")
   AAdd(aUrls, "https://httpbin.org/headers")
   AAdd(aUrls, "invalid-url")  // URL inválida de propósito

   ? "Processando", Len(aUrls), "requisições..."
   ? ""

   FOR i := 1 TO Len(aUrls)
      ? "Requisição", i, "de", Len(aUrls)
      ? "  URL:", aUrls[i]

      // Valida URL primeiro
      IF RUST_URL_VALID(aUrls[i]) != 1
         ? "  Status: URL INVÁLIDA"
         nFailed++
         ? ""
         LOOP
      ENDIF

      cResponse := RUST_HTTP_GET(aUrls[i])

      IF Left(cResponse, 6) != "ERROR:"
         ? "  Status: SUCESSO"
         ? "  Tamanho:", Len(cResponse), "bytes"
         nSuccess++
      ELSE
         ? "  Status: FALHA"
         ? "  Erro:", SubStr(cResponse, 1, 50)
         nFailed++
      ENDIF

      ? ""
   NEXT

   ? "======================================"
   ? "Resumo:"
   ? "  Sucessos:", nSuccess
   ? "  Falhas:", nFailed
   ? "======================================"
   ? ""
   RETURN

// ======================================================================
// Exemplo 4: Tratamento de erros robusto
// ======================================================================

PROCEDURE Example_ErrorHandling()
   LOCAL cUrl, cResponse

   ? "======================================"
   ? "Exemplo 4: Tratamento de Erros"
   ? "======================================"
   ? ""

   // Teste 1: URL não existente
   ? "Teste 1: URL inexistente (404)"
   cUrl := "https://httpbin.org/status/404"
   cResponse := RUST_HTTP_GET(cUrl)
   ? "  Resposta:", SubStr(cResponse, 1, 100)
   ? ""

   // Teste 2: URL inválida
   ? "Teste 2: URL mal formada"
   cUrl := "not-a-valid-url"
   IF RUST_URL_VALID(cUrl) == 1
      cResponse := RUST_HTTP_GET(cUrl)
      ? "  Resposta:", cResponse
   ELSE
      ? "  Validação falhou (como esperado)"
   ENDIF
   ? ""

   // Teste 3: Timeout (simula com servidor lento)
   ? "Teste 3: Servidor com atraso"
   cUrl := "https://httpbin.org/delay/2"
   ? "  Aguardando resposta..."
   cResponse := RUST_HTTP_GET(cUrl)
   IF Left(cResponse, 6) != "ERROR:"
      ? "  Sucesso após delay"
   ELSE
      ? "  Erro:", cResponse
   ENDIF
   ? ""

   RETURN

// ======================================================================
// Exemplo 5: Download de conteúdo
// ======================================================================

PROCEDURE Example_DownloadContent()
   LOCAL cUrl, cResponse, cFile := "downloaded_content.txt", nHandle

   ? "======================================"
   ? "Exemplo 5: Download de Conteúdo"
   ? "======================================"
   ? ""

   cUrl := "https://raw.githubusercontent.com/rust-lang/rust/master/README.md"

   ? "Baixando README do repositório Rust..."
   ? "URL:", cUrl
   ? ""

   cResponse := RUST_HTTP_GET(cUrl)

   IF Left(cResponse, 6) != "ERROR:"
      ? "Download concluído!"
      ? "Tamanho:", Len(cResponse), "bytes"

      // Salva conteúdo em arquivo
      nHandle := FCreate(cFile)
      IF nHandle != -1
         FWrite(nHandle, cResponse)
         FClose(nHandle)
         ? "Arquivo salvo:", cFile
      ELSE
         ? "Erro ao criar arquivo"
      ENDIF
   ELSE
      ? "Erro no download:", cResponse
   ENDIF

   ? ""
   RETURN

// ======================================================================
// Exemplo 6: Informações da biblioteca
// ======================================================================

PROCEDURE Example_LibInfo()
   ? "======================================"
   ? "Informações da Biblioteca"
   ? "======================================"
   ? ""
   ? "Versão:", RUST_VERSION()
   ? "Arquitetura: FFI Rust <-> Harbour"
   ? "Backend HTTP: reqwest"
   ? "Runtime Async: Tokio"
   ? ""
   ? "Características:"
   ? "  ? Proteção contra panics"
   ? "  ? Gerenciamento automático de memória"
   ? "  ? Bridge async-to-sync"
   ? "  ? Thread-safe"
   ? ""
   RETURN

// ======================================================================
// Programa Principal - Execute todos os exemplos
// ======================================================================

PROCEDURE Main()
   LOCAL nOpcao

   CLS

   DO WHILE .T.
      ? ""
      ? "??????????????????????????????????????????"
      ? "?   Exemplos FFI Rust <-> Harbour       ?"
      ? "??????????????????????????????????????????"
      ? ""
      ? "1. GitHub API (GET)"
      ? "2. Envio de dados (POST)"
      ? "3. Múltiplas requisições"
      ? "4. Tratamento de erros"
      ? "5. Download de conteúdo"
      ? "6. Informações da biblioteca"
      ? "7. Executar todos os exemplos"
      ? "0. Sair"
      ? ""

      nOpcao := Val(AllTrim(ReadVar("Escolha uma opção: ")))

      ? ""

      DO CASE
         CASE nOpcao == 1
            Example_GitHubAPI()

         CASE nOpcao == 2
            Example_PostData()

         CASE nOpcao == 3
            Example_MultipleRequests()

         CASE nOpcao == 4
            Example_ErrorHandling()

         CASE nOpcao == 5
            Example_DownloadContent()

         CASE nOpcao == 6
            Example_LibInfo()

         CASE nOpcao == 7
            Example_LibInfo()
            Example_GitHubAPI()
            Example_PostData()
            Example_MultipleRequests()
            Example_ErrorHandling()
            Example_DownloadContent()

         CASE nOpcao == 0
            ? "Encerrando..."
            EXIT

         OTHERWISE
            ? "Opção inválida!"
      ENDCASE

      ? ""
      ? "Pressione ENTER para continuar..."
      ReadVar("")
      CLS
   ENDDO

   RETURN

// Helper function para leitura de input
STATIC FUNCTION ReadVar(cPrompt)
   LOCAL cInput := Space(200)

   ?? cPrompt
   @ Row(), Col() GET cInput
   READ

   RETURN AllTrim(cInput)
