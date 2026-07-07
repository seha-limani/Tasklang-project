%{
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "parser.tab.h"

extern char *yytext;

int line_num = 1;

void lexer_error(const char *msg) {
    fprintf(stderr, "[LEXER ERROR] Line %d: %s near '%s'\n", line_num, msg, yytext);
}
%}

DIGIT       [0-9]
LETTER      [a-zA-Z_]
IDENT       {LETTER}({LETTER}|{DIGIT})*
TIME        {DIGIT}{DIGIT}:{DIGIT}{DIGIT}
STRING      \"[^\"\n]*\"
WHITESPACE  [ \t\r]+
COMMENT     #[^\n]*

%%

{WHITESPACE}    { }
{COMMENT}       { }
\n              { line_num++; }

"TASK"          { return TASK; }
"RUN"           { return RUN; }
"EVERY"         { return EVERY; }
"DAY"           { return DAY; }
"WEEK"          { return WEEK; }
"AT"            { return AT; }
"AFTER"         { return AFTER; }
"BEFORE"        { return BEFORE; }
"IF"            { return IF; }
"ON"            { return ON; }
"DEPENDS"       { return DEPENDS; }

"success"|"SUCCESS"      { return SUCCESS; }
"failure"|"FAILURE"      { return FAILURE; }

"MONDAY"        { yylval.str = strdup(yytext); return DAY_NAME; }
"TUESDAY"       { yylval.str = strdup(yytext); return DAY_NAME; }
"WEDNESDAY"     { yylval.str = strdup(yytext); return DAY_NAME; }
"THURSDAY"      { yylval.str = strdup(yytext); return DAY_NAME; }
"FRIDAY"        { yylval.str = strdup(yytext); return DAY_NAME; }
"SATURDAY"      { yylval.str = strdup(yytext); return DAY_NAME; }
"SUNDAY"        { yylval.str = strdup(yytext); return DAY_NAME; }


{TIME} {
    int h, m;
    sscanf(yytext, "%d:%d", &h, &m);

    if (h > 23 || m > 59) {
        lexer_error("Invalid time format");
    }

    yylval.str = strdup(yytext);
    return TIME;
}
{STRING}        { yylval.str = strdup(yytext); return STRING; }
{IDENT}         { yylval.str = strdup(yytext); return IDENTIFIER; }

"{"             { return LBRACE; }
"}"             { return RBRACE; }

\"[^\"\n]*      { lexer_error("Unterminated string literal"); }

.               { lexer_error("Unknown character"); }

%%

int yywrap(void) {
    return 1;
}
