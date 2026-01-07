# ====================================================================
# Makefile - Ponte FFI Rust <-> Harbour
# ====================================================================

# Configurações
RUST_DIR = src_rust
TARGET_DIR = $(RUST_DIR)/target/release
PRG_MAIN = main.prg
PRG_EXAMPLES = examples.prg
OUTPUT_MAIN = harbour_http
OUTPUT_EXAMPLES = harbour_http_examples

# Detecta sistema operacional
UNAME_S := $(shell uname -s)
ifeq ($(UNAME_S),Linux)
    LIB_EXT = so
    LIB_PREFIX = lib
    LDPATH_VAR = LD_LIBRARY_PATH
endif
ifeq ($(UNAME_S),Darwin)
    LIB_EXT = dylib
    LIB_PREFIX = lib
    LDPATH_VAR = DYLD_LIBRARY_PATH
endif
ifeq ($(OS),Windows_NT)
    LIB_EXT = dll
    LIB_PREFIX =
    LDPATH_VAR = PATH
endif

LIB_NAME = comparta_http
LIB_FILE = $(TARGET_DIR)/$(LIB_PREFIX)$(LIB_NAME).$(LIB_EXT)

# Cores para output
RED = \033[0;31m
GREEN = \033[0;32m
YELLOW = \033[1;33m
NC = \033[0m

# ====================================================================
# Alvos principais
# ====================================================================

.PHONY: all clean test rust harbour examples help install

# Alvo padrão
all: rust harbour

# Compila a biblioteca Rust
rust:
	@echo "$(GREEN)Compilando biblioteca Rust...$(NC)"
	@cd $(RUST_DIR) && cargo build --release
	@echo "$(GREEN)? Biblioteca compilada: $(LIB_FILE)$(NC)"

# Compila o programa principal Harbour
harbour: rust
	@echo "$(GREEN)Compilando programa Harbour...$(NC)"
	@hbmk2 $(PRG_MAIN) \
		-L$(TARGET_DIR) \
		-l$(LIB_NAME) \
		-workdir=.hbmk \
		-o$(OUTPUT_MAIN)
	@echo "$(GREEN)? Executável criado: $(OUTPUT_MAIN)$(NC)"
	@echo "$(YELLOW)Execute com: $(LDPATH_VAR)=$(TARGET_DIR):$$$(LDPATH_VAR) ./$(OUTPUT_MAIN)$(NC)"

# Compila os exemplos
examples: rust
	@echo "$(GREEN)Compilando exemplos Harbour...$(NC)"
	@hbmk2 $(PRG_EXAMPLES) \
		-L$(TARGET_DIR) \
		-l$(LIB_NAME) \
		-workdir=.hbmk \
		-o$(OUTPUT_EXAMPLES)
	@echo "$(GREEN)? Executável criado: $(OUTPUT_EXAMPLES)$(NC)"

# Executa testes Rust
test:
	@echo "$(GREEN)Executando testes Rust...$(NC)"
	@cd $(RUST_DIR) && cargo test --release

# Executa o programa principal
run: harbour
	@echo "$(GREEN)Executando $(OUTPUT_MAIN)...$(NC)"
	@$(LDPATH_VAR)=$(TARGET_DIR):$$$(LDPATH_VAR) ./$(OUTPUT_MAIN)

# Executa os exemplos
run-examples: examples
	@echo "$(GREEN)Executando exemplos...$(NC)"
	@$(LDPATH_VAR)=$(TARGET_DIR):$$$(LDPATH_VAR) ./$(OUTPUT_EXAMPLES)

# Limpa arquivos compilados
clean:
	@echo "$(YELLOW)Limpando arquivos compilados...$(NC)"
	@cd $(RUST_DIR) && cargo clean
	@rm -rf .hbmk
	@rm -f $(OUTPUT_MAIN) $(OUTPUT_EXAMPLES)
	@rm -f *.o *.c *.ppo
	@echo "$(GREEN)? Limpeza concluída$(NC)"

# Instala a biblioteca no sistema (requer sudo)
install: rust
	@echo "$(YELLOW)Instalando biblioteca no sistema...$(NC)"
ifeq ($(UNAME_S),Linux)
	@sudo cp $(LIB_FILE) /usr/local/lib/
	@sudo ldconfig
	@echo "$(GREEN)? Biblioteca instalada em /usr/local/lib/$(NC)"
else ifeq ($(UNAME_S),Darwin)
	@sudo cp $(LIB_FILE) /usr/local/lib/
	@echo "$(GREEN)? Biblioteca instalada em /usr/local/lib/$(NC)"
else
	@echo "$(RED)Instalação não suportada neste sistema$(NC)"
endif

# Verifica dependências
check-deps:
	@echo "$(GREEN)Verificando dependências...$(NC)"
	@command -v cargo >/dev/null 2>&1 || { echo "$(RED)? Rust não encontrado$(NC)"; exit 1; }
	@echo "$(GREEN)? Rust: $$(cargo --version)$(NC)"
	@command -v hbmk2 >/dev/null 2>&1 || { echo "$(YELLOW)? Harbour não encontrado$(NC)"; }
	@command -v hbmk2 >/dev/null 2>&1 && echo "$(GREEN)? Harbour: $$(hbmk2 --version 2>&1 | head -n1)$(NC)" || true

# Mostra informações de debug
debug:
	@echo "======================================"
	@echo "Informações de Debug"
	@echo "======================================"
	@echo "Sistema: $(UNAME_S)"
	@echo "Extensão da lib: $(LIB_EXT)"
	@echo "Arquivo da lib: $(LIB_FILE)"
	@echo "LDPATH_VAR: $(LDPATH_VAR)"
	@echo "Rust dir: $(RUST_DIR)"
	@echo "Target dir: $(TARGET_DIR)"
	@echo ""
	@echo "Arquivos Rust:"
	@ls -lh $(LIB_FILE) 2>/dev/null || echo "  Biblioteca não compilada"
	@echo ""
	@echo "Executáveis Harbour:"
	@ls -lh $(OUTPUT_MAIN) 2>/dev/null || echo "  $(OUTPUT_MAIN) não compilado"
	@ls -lh $(OUTPUT_EXAMPLES) 2>/dev/null || echo "  $(OUTPUT_EXAMPLES) não compilado"

# Rebuild completo (limpa e recompila)
rebuild: clean all

# Benchmark simples
bench:
	@echo "$(GREEN)Executando benchmarks Rust...$(NC)"
	@cd $(RUST_DIR) && cargo bench

# Verifica formatação do código Rust
fmt-check:
	@echo "$(GREEN)Verificando formatação Rust...$(NC)"
	@cd $(RUST_DIR) && cargo fmt -- --check

# Formata o código Rust
fmt:
	@echo "$(GREEN)Formatando código Rust...$(NC)"
	@cd $(RUST_DIR) && cargo fmt

# Linter Rust (clippy)
lint:
	@echo "$(GREEN)Executando linter Rust...$(NC)"
	@cd $(RUST_DIR) && cargo clippy -- -D warnings

# Mostra ajuda
help:
	@echo "======================================"
	@echo "Makefile - Ponte FFI Rust <-> Harbour"
	@echo "======================================"
	@echo ""
	@echo "Alvos disponíveis:"
	@echo ""
	@echo "  make all            - Compila Rust + Harbour (padrão)"
	@echo "  make rust           - Compila apenas a biblioteca Rust"
	@echo "  make harbour        - Compila programa principal Harbour"
	@echo "  make examples       - Compila exemplos Harbour"
	@echo "  make test           - Executa testes Rust"
	@echo "  make run            - Executa programa principal"
	@echo "  make run-examples   - Executa exemplos"
	@echo "  make clean          - Remove arquivos compilados"
	@echo "  make install        - Instala biblioteca no sistema"
	@echo "  make rebuild        - Limpa e recompila tudo"
	@echo "  make check-deps     - Verifica dependências"
	@echo "  make debug          - Mostra informações de debug"
	@echo "  make fmt            - Formata código Rust"
	@echo "  make fmt-check      - Verifica formatação"
	@echo "  make lint           - Executa linter (clippy)"
	@echo "  make bench          - Executa benchmarks"
	@echo "  make help           - Mostra esta ajuda"
	@echo ""
	@echo "Exemplos:"
	@echo ""
	@echo "  make                # Compila tudo"
	@echo "  make test           # Roda testes"
	@echo "  make run            # Compila e executa"
	@echo "  make clean rebuild  # Rebuild completo"
	@echo ""
