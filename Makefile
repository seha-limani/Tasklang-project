# ─── TaskLang++ Makefile ───────────────────────────────────────────────────
# Usage:
#   make          – build the tasklang binary
#   make test     – run all sample input files
#   make clean    – remove generated files

CC      = gcc
CFLAGS  = -Wall -Wextra -g
TARGET  = tasklang

all: $(TARGET)

# Step 1: Generate parser C code from parser.y (Bison)
parser.tab.c parser.tab.h: parser.y
	bison -d -v parser.y

# Step 2: Generate lexer C code from lexer.l (Flex)
lex.yy.c: lexer.l parser.tab.h
	flex lexer.l

# Step 3: Compile everything into a single binary
$(TARGET): parser.tab.c lex.yy.c
	$(CC) $(CFLAGS) -o $(TARGET) parser.tab.c lex.yy.c -lfl

# ─── Test runner ─────────────────────────────────────────────────────────────
test: $(TARGET)
	@echo "═══════════════════════════════════════════════"
	@echo "  TEST 1 — Simple Daily Task"
	@echo "═══════════════════════════════════════════════"
	./$(TARGET) tests/test1_daily.txt
	@echo ""

	@echo "═══════════════════════════════════════════════"
	@echo "  TEST 2 — Multi-step Workflow with Conditions"
	@echo "═══════════════════════════════════════════════"
	./$(TARGET) tests/test2_workflow.txt
	@echo ""

	@echo "═══════════════════════════════════════════════"
	@echo "  TEST 3 — Multiple Dependencies"
	@echo "═══════════════════════════════════════════════"
	./$(TARGET) tests/test3_dependencies.txt
	@echo ""

	@echo "═══════════════════════════════════════════════"
	@echo "  TEST 4 — Circular Dependency Detection"
	@echo "═══════════════════════════════════════════════"
	./$(TARGET) tests/test4_circular.txt
	@echo ""

	@echo "═══════════════════════════════════════════════"
	@echo "  TEST 5 — Weekly Schedule"
	@echo "═══════════════════════════════════════════════"
	./$(TARGET) tests/test5_weekly.txt
	@echo ""

	@echo "═══════════════════════════════════════════════"
	@echo "  TEST 6 — INVALID: Missing RUN statement"
	@echo "═══════════════════════════════════════════════"
	./$(TARGET) tests/test6_invalid_no_run.txt || true
	@echo ""

	@echo "═══════════════════════════════════════════════"
	@echo "  TEST 7 — INVALID: Bad syntax"
	@echo "═══════════════════════════════════════════════"
	./$(TARGET) tests/test7_invalid_syntax.txt || true
	@echo ""

	@echo "═══════════════════════════════════════════════"
	@echo "  TEST 8 — DEPENDS ON syntax"
	@echo "═══════════════════════════════════════════════"
	./$(TARGET) tests/test8_depends_on.txt
	@echo ""

      
# ─── Clean ───────────────────────────────────────────────────────────────────
clean:
	rm -f $(TARGET) parser.tab.c parser.tab.h parser.output lex.yy.c

.PHONY: all test clean
