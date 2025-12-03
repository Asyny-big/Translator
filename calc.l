%{
   #include "calc.tab.h"
   #include <stdlib.h>
   #include <string.h>
%}

%%
"int"               { return INT; }
"main"              { return MAIN; }
"return"            { return RETURN; }
"cout"              { return COUT; }

"<<"                { return SHIFT; }

"=="                { return EQ; }
"!="                { return NE; }
"<="                { return LE; }
">="                { return GE; }

"&&"                { return AND; }
"||"                { return OR; }

[0-9]+              {
                  /* Преобразуем текст числа в int и кладём в yylval.ival */
                  yylval.ival = atoi(yytext);
                  return NUMBER; 
               }

[a-zA-Z_][a-zA-Z0-9_]* {
                  yylval.sval = _strdup(yytext);
                  return ID;
                }

"{"                 { return '{'; }
"}"                 { return '}'; }
"("                 { return '('; }
")"                 { return ')'; }
";"                 { return ';'; }
"="                 { return '='; }
"<"                 { return '<'; }
">"                 { return '>'; }
"+"                 { return '+'; }
"-"                 { return '-'; }
"*"                 { return '*'; }
"/"                 { return '/'; }

[ \t\r\n]+          { /* skip */ }

.                   { return yytext[0]; }

%%

/* Функция, которую flex вызывает в конце ввода */
int yywrap() { return 1; }