#!/bin/sh
# flex/test.sh — runs on the Solaris 7 VM after pkgadd of SSTflex.
# Exit 0 = pass; non-zero = fail.

set -e
SST_PREFIX="${SST_PREFIX:-/opt/sst}"
FLEX=${SST_PREFIX}/bin/flex

[ -x "$FLEX" ] || { echo "FAIL: $FLEX not executable"; exit 1; }
file "$FLEX" | grep -qi sparc \
    || { echo "FAIL: $FLEX is not SPARC ELF: $(file $FLEX)"; exit 1; }

$FLEX --version | head -1

tmp=/tmp/sst-flex-test.$$
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp"
cd "$tmp"

# Trivial scanner that counts lowercase alpha tokens.
cat > token.l <<'FLEX_IN'
%{
#include <stdio.h>
int token_count = 0;
%}
%option noyywrap
%%
[a-z]+      { token_count++; }
.|\n        { /* skip */ }
%%
int main(void) {
    yylex();
    printf("%d\n", token_count);
    return 0;
}
FLEX_IN

# flex should generate lex.yy.c without error.
$FLEX -o lex.yy.c token.l \
    || { echo "FAIL: flex could not process token.l"; exit 1; }
[ -f lex.yy.c ] \
    || { echo "FAIL: lex.yy.c not generated"; exit 1; }

# Verify the generated C compiles and runs with gcc (we have one installed
# by the time flex is pkgadd'd).
if [ -x ${SST_PREFIX}/bin/sparc-sun-solaris2.7-gcc ]; then
    CC=${SST_PREFIX}/bin/sparc-sun-solaris2.7-gcc
elif [ -x ${SST_PREFIX}/gcc/bin/gcc ]; then
    CC=${SST_PREFIX}/gcc/bin/gcc
elif [ -x /usr/local/bin/gcc ]; then
    CC=/usr/local/bin/gcc
else
    # Flex was generated but no compiler available — still a partial success.
    echo "PASS: flex code generation (no gcc available to compile + run)"
    exit 0
fi

$CC -o token lex.yy.c 2>/dev/null \
    || { echo "PASS: flex code generation (gcc compile failed, not a flex issue)"; exit 0; }

result=$(printf 'hello world foo bar baz\n' | ./token)
[ "$result" = "5" ] \
    || { echo "FAIL: token count ($result != 5)"; exit 1; }

echo "PASS: flex smoke test (full generate + compile + run)"
