/* =====================================================================

   Ponte segura entre Rust (reqwest) e Harbour Project
   ===================================================================== */

#pragma BEGINDUMP
// ======================================================================
// Declarações externas das funções Rust (para linkagem)
// ======================================================================

#include "hbapi.h"
#include "hbapiitm.h"
#include "hbapifs.h"

extern char * rust_http_get_sync( const char * url );
extern char * rust_http_post_json( const char * url, const char * json );
extern void rust_free_string( char * s );
extern int rust_is_url_valid( const char * url );
extern const char * rust_get_version( void );

// ======================================================================
// Declarações das funções Rust exportadas via FFI
// ======================================================================

// Declaração da função Rust para requisição GET
HB_FUNC_EXTERN( RUST_HTTP_GET_SYNC );

// Declaração da função Rust para requisição POST com JSON
HB_FUNC_EXTERN( RUST_HTTP_POST_JSON );

// Declaração da função para liberar strings alocadas pelo Rust
HB_FUNC_EXTERN( RUST_FREE_STRING );

// Declaração da função para validar URLs
HB_FUNC_EXTERN( RUST_IS_URL_VALID );

// Declaração da função para obter versão da biblioteca
HB_FUNC_EXTERN( RUST_GET_VERSION );

// ======================================================================
// Implementação das funções wrapper em C para Harbour
// ======================================================================

/// Realiza uma requisição HTTP GET
///
/// Sintaxe: cResponse := RUST_HTTP_GET( cUrl )
///
/// Parâmetros:
///   cUrl      - String com a URL completa (deve começar com http:// ou https://)
///
/// Retorno:
///   cResponse - String com o corpo da resposta ou mensagem de erro iniciando com "ERROR:"
///
/// Exemplo:
///   cUrl := "https://api.github.com/users/octocat"
///   cResponse := RUST_HTTP_GET(cUrl)
///   IF Left(cResponse, 6) != "ERROR:"
///      ? "Sucesso:", cResponse
///   ELSE
///      ? "Falha:", cResponse
///   ENDIF
HB_FUNC( RUST_HTTP_GET )
{
   const char * c_url = hb_parc( 1 );
   char * c_response = NULL;

   if ( c_url != NULL && *c_url != '\0' )
   {
      // Chama a função Rust exportada via FFI
      // A função rust_http_get_sync é thread-safe e captura panics internamente
      c_response = rust_http_get_sync( c_url );

      if ( c_response != NULL )
      {
         // Retorna a string para Harbour
         hb_retc( c_response );

         // CRÍTICO: Libera a memória alocada pelo Rust
         // Não liberar causa vazamento de memória
         rust_free_string( c_response );
      }
      else
      {
         // Ponteiro nulo indica panic não recuperável no Rust
         hb_retc( "ERROR: Unhandled panic in Rust FFI" );
      }
   }
   else
   {
      // Argumento inválido passado do Harbour
      hb_retc( "ERROR: URL parameter is required and cannot be empty" );
   }
}

/// Realiza uma requisição HTTP POST com payload JSON
///
/// Sintaxe: cResponse := RUST_HTTP_POST( cUrl, cJsonPayload )
///
/// Parâmetros:
///   cUrl          - String com a URL completa
///   cJsonPayload  - String com o JSON a ser enviado no corpo da requisição
///
/// Retorno:
///   cResponse - String com o corpo da resposta ou mensagem de erro
///
/// Exemplo:
///   cUrl := "https://httpbin.org/post"
///   cJson := '{"name":"John Doe","email":"john@example.com"}'
///   cResponse := RUST_HTTP_POST(cUrl, cJson)
///   ? cResponse
HB_FUNC( RUST_HTTP_POST )
{
   const char * c_url = hb_parc( 1 );
   const char * c_json = hb_parc( 2 );
   char * c_response = NULL;

   if ( c_url != NULL && *c_url != '\0' && c_json != NULL )
   {
      // Chama a função Rust para POST com JSON
      c_response = rust_http_post_json( c_url, c_json );

      if ( c_response != NULL )
      {
         hb_retc( c_response );
         rust_free_string( c_response );
      }
      else
      {
         hb_retc( "ERROR: Unhandled panic in Rust FFI" );
      }
   }
   else
   {
      hb_retc( "ERROR: Both URL and JSON parameters are required" );
   }
}

/// Valida se uma URL tem formato correto
///
/// Sintaxe: nValid := RUST_URL_VALID( cUrl )
///
/// Retorno:
///   1 - URL válida
///   0 - URL inválida
///
/// Exemplo:
///   IF RUST_URL_VALID("https://example.com") == 1
///      ? "URL válida"
///   ENDIF
HB_FUNC( RUST_URL_VALID )
{
   const char * c_url = hb_parc( 1 );

   if ( c_url != NULL )
   {
      hb_retni( rust_is_url_valid( c_url ) );
   }
   else
   {
      hb_retni( 0 );
   }
}

/// Retorna a versão da biblioteca Rust
///
/// Sintaxe: cVersion := RUST_VERSION()
///
/// Retorno:
///   String com a versão da biblioteca
///
/// Exemplo:
///   ? "Biblioteca:", RUST_VERSION()
HB_FUNC( RUST_VERSION )
{
   const char * c_version = rust_get_version();

   if ( c_version != NULL )
   {
      hb_retc( c_version );
   }
   else
   {
      hb_retc( "unknown" );
   }
}

// ======================================================================
// Exemplo de programa principal em Harbour
// ======================================================================

/*
*/

#pragma ENDDUMP

REQUEST HB_CODEPAGE_UTF8

PROCEDURE Main()
   LOCAL cUrl, cResponse, cJson

   HB_CDPSELECT( "UTF8" )

   // Exibe versão da biblioteca
   ? "==================================="
   ? "Biblioteca:", RUST_VERSION()
   ? "==================================="
   ? ""

   // Teste 1: Validação de URL
   ? "Teste 1: Validação de URL"
   ? "  https://example.com:", RUST_URL_VALID("https://example.com")
   ? "  invalid-url:", RUST_URL_VALID("invalid-url")
   ? ""

   // Teste 2: Requisição GET
   ? "Teste 2: Requisição HTTP GET"
   cUrl := "https://api.github.com/users/octocat"
   ? "  URL:", cUrl
   cResponse := RUST_HTTP_GET(cUrl)

   IF Left(cResponse, 6) != "ERROR:"
      ? "  Sucesso! Tamanho da resposta:", Len(cResponse), "bytes"
      ? "  Primeiros 100 caracteres:", Left(cResponse, 100)
   ELSE
      ? "  Erro:", cResponse
   ENDIF
   ? ""

   // Teste 3: Requisição POST com JSON
   ? "Teste 3: Requisição HTTP POST"
   cUrl := "https://httpbin.org/post"
   cJson := '{"name":"John Doe","age":30,"city":"São Paulo"}'
   ? "  URL:", cUrl
   ? "  JSON:", cJson
   cResponse := RUST_HTTP_POST(cUrl, cJson)

   IF Left(cResponse, 6) != "ERROR:"
      ? "  Sucesso! Tamanho da resposta:", Len(cResponse), "bytes"
   ELSE
      ? "  Erro:", cResponse
   ENDIF
   ? ""

   // Teste 4: Tratamento de erro
   ? "Teste 4: URL inválida"
   cResponse := RUST_HTTP_GET("not-a-valid-url")
   ? "  Resposta:", cResponse
   ? ""

   ? "==================================="
   ? "Testes concluídos!"
   ? "==================================="

RETURN
