#!/bin/bash

# ====================================================================
# Script de Build - Ponte FFI Rust <-> Harbour
# ====================================================================

set -e  # Sai em caso de erro

echo "======================================"
echo "Build: Ponte FFI Rust <-> Harbour"
echo "======================================"
echo ""

# Cores para output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Diretórios
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RUST_DIR="$SCRIPT_DIR/src_rust"
TARGET_DIR="$RUST_DIR/target/release"

# ====================================================================
# 1. Verificar pré-requisitos
# ====================================================================

echo "1. Verificando pré-requisitos..."

# Verifica Rust
if ! command -v cargo &> /dev/null; then
    echo -e "${RED}? Rust não encontrado!${NC}"
    echo "  Instale com: curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh"
    exit 1
fi
echo -e "${GREEN}? Rust encontrado: $(cargo --version)${NC}"

# Verifica Harbour (opcional para build apenas da lib Rust)
if command -v hbmk2 &> /dev/null; then
    echo -e "${GREEN}? Harbour encontrado: $(hbmk2 --version 2>&1 | head -n1)${NC}"
    HAS_HARBOUR=1
else
    echo -e "${YELLOW}? Harbour não encontrado - apenas a biblioteca Rust será compilada${NC}"
    HAS_HARBOUR=0
fi

echo ""

# ====================================================================
# 2. Build da biblioteca Rust
# ====================================================================

echo "2. Compilando biblioteca Rust..."
cd "$RUST_DIR"

# Build release otimizado
cargo build --release

if [ $? -eq 0 ]; then
    echo -e "${GREEN}? Biblioteca Rust compilada com sucesso!${NC}"

    # Mostra informações sobre a biblioteca gerada
    if [ -f "$TARGET_DIR/libcomparta_http.so" ]; then
        LIB_FILE="$TARGET_DIR/libcomparta_http.so"
        echo "  Arquivo: $LIB_FILE"
        echo "  Tamanho: $(du -h "$LIB_FILE" | cut -f1)"
    elif [ -f "$TARGET_DIR/libcomparta_http.dylib" ]; then
        LIB_FILE="$TARGET_DIR/libcomparta_http.dylib"
        echo "  Arquivo: $LIB_FILE"
        echo "  Tamanho: $(du -h "$LIB_FILE" | cut -f1)"
    elif [ -f "$TARGET_DIR/comparta_http.dll" ]; then
        LIB_FILE="$TARGET_DIR/comparta_http.dll"
        echo "  Arquivo: $LIB_FILE"
        echo "  Tamanho: $(du -h "$LIB_FILE" | cut -f1)"
    fi
else
    echo -e "${RED}? Falha ao compilar biblioteca Rust${NC}"
    exit 1
fi

echo ""

# ====================================================================
# 3. Executar testes Rust
# ====================================================================

echo "3. Executando testes Rust..."
cargo test --release

if [ $? -eq 0 ]; then
    echo -e "${GREEN}? Todos os testes passaram!${NC}"
else
    echo -e "${YELLOW}? Alguns testes falharam${NC}"
fi

echo ""

# ====================================================================
# 4. Build do executável Harbour (opcional)
# ====================================================================

if [ $HAS_HARBOUR -eq 1 ]; then
    echo "4. Compilando executável Harbour..."
    cd "$SCRIPT_DIR"

    # Detecta biblioteca dinâmica
    if [ -f "$TARGET_DIR/libcomparta_http.so" ]; then
        LIB_NAME="comparta_http"
        LIB_EXT="so"
    elif [ -f "$TARGET_DIR/libcomparta_http.dylib" ]; then
        LIB_NAME="comparta_http"
        LIB_EXT="dylib"
    elif [ -f "$TARGET_DIR/comparta_http.dll" ]; then
        LIB_NAME="comparta_http"
        LIB_EXT="dll"
    else
        echo -e "${RED}? Biblioteca dinâmica não encontrada${NC}"
        exit 1
    fi

    # Compila com hbmk2
    # Nota: Ajuste os parâmetros conforme necessário para sua instalação do Harbour
    hbmk2 main.prg \
        -L"$TARGET_DIR" \
        -l"$LIB_NAME" \
        -workdir=.hbmk \
        -o"harbour_http_example"

    if [ $? -eq 0 ]; then
        echo -e "${GREEN}? Executável Harbour compilado com sucesso!${NC}"
        echo "  Execute: ./harbour_http_example"

        # Configura LD_LIBRARY_PATH para encontrar a biblioteca
        echo ""
        echo -e "${YELLOW}Nota: Configure o path da biblioteca antes de executar:${NC}"
        echo "  export LD_LIBRARY_PATH=$TARGET_DIR:\$LD_LIBRARY_PATH"
        echo "  ./harbour_http_example"
    else
        echo -e "${RED}? Falha ao compilar executável Harbour${NC}"
        exit 1
    fi
else
    echo "4. Compilação Harbour pulada (hbmk2 não encontrado)"
fi

echo ""

# ====================================================================
# 5. Resumo
# ====================================================================

echo "======================================"
echo "Build concluído com sucesso!"
echo "======================================"
echo ""
echo "Próximos passos:"
echo ""
echo "1. Testar a biblioteca Rust:"
echo "   cd $RUST_DIR"
echo "   cargo test"
echo ""
echo "2. Executar exemplo Harbour (se compilado):"
echo "   export LD_LIBRARY_PATH=$TARGET_DIR:\$LD_LIBRARY_PATH"
echo "   ./harbour_http_example"
echo ""
echo "3. Integrar em seu projeto:"
echo "   - Link contra: $LIB_FILE"
echo "   - Include: main.prg (wrappers FFI)"
echo ""
