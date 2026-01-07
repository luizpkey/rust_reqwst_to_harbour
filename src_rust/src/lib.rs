//! Biblioteca FFI para ponte entre Rust (reqwest) e Harbour Project
//!
//! Esta biblioteca implementa uma camada segura de FFI com as seguintes características:
//! - Proteção contra panics usando std::panic::catch_unwind
//! - Gerenciamento seguro de memória com CString
//! - Bridge async-to-sync usando Tokio runtime
//! - Tratamento de erros robusto com retorno de ponteiro nulo em caso de falha

use std::ffi::{CStr, CString};
use std::os::raw::c_char;
use std::panic;
use std::sync::OnceLock;
use tokio::runtime::Runtime;

static RUNTIME: OnceLock<Runtime> = OnceLock::new();

/// Inicializa o runtime Tokio uma única vez
fn get_runtime() -> &'static Runtime {
    RUNTIME.get_or_init(|| Runtime::new().expect("Failed to create Tokio runtime"))
}

/// Macro helper para capturar panics e retornar ponteiro nulo
macro_rules! catch_panic {
    ($body:expr) => {
        match panic::catch_unwind(panic::AssertUnwindSafe(|| $body)) {
            Ok(result) => result,
            Err(_) => {
                // Em caso de panic, retorna um erro formatado
                match CString::new("PANIC: Unhandled panic in Rust FFI") {
                    Ok(s) => s.into_raw(),
                    Err(_) => std::ptr::null_mut(),
                }
            }
        }
    };
}

/// Realiza uma requisição HTTP GET síncrona para a URL fornecida.
///
/// # Segurança
///
/// Esta função aceita um ponteiro C (`*const c_char`) que DEVE:
/// - Ser um ponteiro válido para uma string C terminada em nulo
/// - Permanecer válido durante toda a chamada da função
///
/// A string retornada é alocada no heap e DEVE ser liberada pelo chamador
/// usando `comparta_free_string`. Caso contrário, ocorrerá vazamento de memória.
///
/// # Retorno
///
/// - Ponteiro válido (*mut c_char): Sucesso - contém o corpo da resposta HTTP
/// - Ponteiro nulo (null): Falha - erro ao processar requisição ou panic capturado
///
/// # Exemplo Harbour
///
/// ```harbour
/// cUrl := "https://api.github.com/users/octocat"
/// cResponse := rust_http_get_sync(cUrl)
/// IF !Empty(cResponse)
///    ? "Resposta:", cResponse
///    rust_free_string(cResponse)
/// ELSE
///    ? "Erro na requisição"
/// ENDIF
/// ```
#[no_mangle]
pub extern "C" fn rust_http_get_sync(url_ptr: *const c_char) -> *mut c_char {
    catch_panic!({
        // Valida o ponteiro da URL
        if url_ptr.is_null() {
            return CString::new("ERROR: URL pointer is null")
                .unwrap_or_else(|_| CString::new("ERROR").unwrap())
                .into_raw();
        }

        // Converte o ponteiro C para uma string Rust
        let url_c_str = unsafe { CStr::from_ptr(url_ptr) };
        let url = match url_c_str.to_str() {
            Ok(s) => s,
            Err(_) => {
                return CString::new("ERROR: Invalid UTF-8 in URL")
                    .unwrap_or_else(|_| CString::new("ERROR").unwrap())
                    .into_raw();
            }
        };

        // Obtém o runtime Tokio compartilhado
        let rt = get_runtime();

        // Executa a requisição assíncrona de forma síncrona
        let response_body = rt.block_on(async {
            match reqwest::get(url).await {
                Ok(response) => {
                    let status = response.status();
                    if !status.is_success() {
                        return format!("ERROR: HTTP status {}", status);
                    }
                    match response.text().await {
                        Ok(text) => text,
                        Err(e) => format!("ERROR: Failed to read response body: {}", e),
                    }
                }
                Err(e) => format!("ERROR: HTTP request failed: {}", e),
            }
        });

        // Converte a resposta para CString e retorna o ponteiro bruto
        match CString::new(response_body) {
            Ok(c_string) => c_string.into_raw(),
            Err(_) => CString::new("ERROR: Response contains null byte")
                .unwrap_or_else(|_| CString::new("ERROR").unwrap())
                .into_raw(),
        }
    })
}

/// Realiza uma requisição HTTP POST com JSON payload.
///
/// # Segurança
///
/// Ambos os ponteiros (`url_ptr` e `json_ptr`) DEVEM:
/// - Ser ponteiros válidos para strings C terminadas em nulo
/// - Permanecer válidos durante toda a chamada da função
///
/// A string retornada DEVE ser liberada usando `comparta_free_string`.
///
/// # Retorno
///
/// - Ponteiro válido: Sucesso - contém o corpo da resposta HTTP
/// - Ponteiro nulo: Falha - erro ao processar requisição ou panic capturado
///
/// # Exemplo Harbour
///
/// ```harbour
/// cUrl := "https://httpbin.org/post"
/// cJson := '{"name":"John","age":30}'
/// cResponse := rust_http_post_json(cUrl, cJson)
/// IF !Empty(cResponse)
///    ? "Resposta:", cResponse
///    rust_free_string(cResponse)
/// ENDIF
/// ```
#[no_mangle]
pub extern "C" fn rust_http_post_json(
    url_ptr: *const c_char,
    json_ptr: *const c_char,
) -> *mut c_char {
    catch_panic!({
        // Valida os ponteiros
        if url_ptr.is_null() {
            return CString::new("ERROR: URL pointer is null")
                .unwrap_or_else(|_| CString::new("ERROR").unwrap())
                .into_raw();
        }
        if json_ptr.is_null() {
            return CString::new("ERROR: JSON pointer is null")
                .unwrap_or_else(|_| CString::new("ERROR").unwrap())
                .into_raw();
        }

        // Converte os ponteiros C para strings Rust
        let url_c_str = unsafe { CStr::from_ptr(url_ptr) };
        let url = match url_c_str.to_str() {
            Ok(s) => s,
            Err(_) => {
                return CString::new("ERROR: Invalid UTF-8 in URL")
                    .unwrap_or_else(|_| CString::new("ERROR").unwrap())
                    .into_raw();
            }
        };

        let json_c_str = unsafe { CStr::from_ptr(json_ptr) };
        let json = match json_c_str.to_str() {
            Ok(s) => s,
            Err(_) => {
                return CString::new("ERROR: Invalid UTF-8 in JSON")
                    .unwrap_or_else(|_| CString::new("ERROR").unwrap())
                    .into_raw();
            }
        };

        // Obtém o runtime Tokio compartilhado
        let rt = get_runtime();

        // Executa a requisição POST assíncrona de forma síncrona
        let response_body = rt.block_on(async {
            let client = reqwest::Client::new();
            match client
                .post(url)
                .header("Content-Type", "application/json")
                .body(json.to_string())
                .send()
                .await
            {
                Ok(response) => {
                    let status = response.status();
                    if !status.is_success() {
                        return format!("ERROR: HTTP status {}", status);
                    }
                    match response.text().await {
                        Ok(text) => text,
                        Err(e) => format!("ERROR: Failed to read response body: {}", e),
                    }
                }
                Err(e) => format!("ERROR: HTTP POST request failed: {}", e),
            }
        });

        // Converte a resposta para CString e retorna o ponteiro bruto
        match CString::new(response_body) {
            Ok(c_string) => c_string.into_raw(),
            Err(_) => CString::new("ERROR: Response contains null byte")
                .unwrap_or_else(|_| CString::new("ERROR").unwrap())
                .into_raw(),
        }
    })
}

/// Libera a memória de uma string alocada pelo Rust.
///
/// # Segurança
///
/// Esta função DEVE ser chamada exatamente uma vez para cada ponteiro retornado
/// por `rust_http_get_sync` ou `rust_http_post_json`.
///
/// O ponteiro DEVE:
/// - Ter sido criado por uma das funções desta biblioteca
/// - Não ser nulo (nulo é ignorado silenciosamente)
/// - Não ser usado após esta chamada (use-after-free)
///
/// # Exemplo Harbour
///
/// ```harbour
/// cResponse := rust_http_get_sync("https://example.com")
/// IF !Empty(cResponse)
///    ? cResponse
///    rust_free_string(cResponse)  // OBRIGATÓRIO
/// ENDIF
/// ```
#[no_mangle]
pub extern "C" fn rust_free_string(s: *mut c_char) {
    // Captura panic para evitar unwinding através da fronteira FFI
    let _ = panic::catch_unwind(|| {
        if !s.is_null() {
            // Reconstrói a CString a partir do ponteiro bruto e a libera automaticamente
            unsafe {
                let _ = CString::from_raw(s);
            }
        }
    });
}

/// Verifica se uma URL é válida (apenas validação básica de formato).
///
/// # Segurança
///
/// O ponteiro DEVE ser válido e apontar para uma string C terminada em nulo.
///
/// # Retorno
///
/// - 1: URL válida
/// - 0: URL inválida ou erro
///
/// # Exemplo Harbour
///
/// ```harbour
/// IF rust_is_url_valid("https://example.com") == 1
///    ? "URL válida"
/// ELSE
///    ? "URL inválida"
/// ENDIF
/// ```
#[no_mangle]
pub extern "C" fn rust_is_url_valid(url_ptr: *const c_char) -> i32 {
    match panic::catch_unwind(|| {
        if url_ptr.is_null() {
            return 0;
        }

        let url_c_str = unsafe { CStr::from_ptr(url_ptr) };
        let url = match url_c_str.to_str() {
            Ok(s) => s,
            Err(_) => return 0,
        };

        // Validação básica
        if url.starts_with("http://") || url.starts_with("https://") {
            1
        } else {
            0
        }
    }) {
        Ok(result) => result,
        Err(_) => 0,
    }
}

/// Versão da biblioteca
///
/// # Retorno
///
/// Ponteiro para string C com a versão. NÃO precisa ser liberado (é estática).
#[no_mangle]
pub extern "C" fn rust_get_version() -> *const c_char {
    match panic::catch_unwind(|| {
        // String estática - não precisa ser liberada
        "comparta_http v0.1.0\0".as_ptr() as *const c_char
    }) {
        Ok(ptr) => ptr,
        Err(_) => std::ptr::null(),
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::ffi::CString;

    #[test]
    fn test_url_validation() {
        let valid_url = CString::new("https://example.com").unwrap();
        assert_eq!(rust_is_url_valid(valid_url.as_ptr()), 1);

        let invalid_url = CString::new("not-a-url").unwrap();
        assert_eq!(rust_is_url_valid(invalid_url.as_ptr()), 0);

        assert_eq!(rust_is_url_valid(std::ptr::null()), 0);
    }

    #[test]
    fn test_version() {
        let version_ptr = rust_get_version();
        assert!(!version_ptr.is_null());

        let version = unsafe { CStr::from_ptr(version_ptr) };
        assert!(version.to_str().unwrap().contains("comparta_http"));
    }

    #[test]
    fn test_free_string_null() {
        // Não deve causar panic
        rust_free_string(std::ptr::null_mut());
    }
}
