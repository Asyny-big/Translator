%{
    #include <stdio.h>   
    #include <stdlib.h>   
    #include <string.h>   
    #include "lex.yy.c"

    // Объявление функции обработки ошибок парсера
    void yyerror(char *s);

    // Вспомогательные функции для работы со строками

    // Копирует строку s в новую динамическую память
    static char* str_dup(const char* s) {
        if (!s) return NULL;                      // если NULL выходим
        size_t len = strlen(s);                   // длина строки без \0
        char* r = (char*)malloc(len + 1);         // выделяем память под копию
        if (!r) { fprintf(stderr, "out of memory\n"); exit(1); }
        memcpy(r, s, len + 1);                    // копируем вместе с завершающим \0
        return r;                                 // возвращаем новую строку
    }

    // Склеивает до трёх строк a + b + c в одну новую
    static char* str_cat3(const char* a, const char* b, const char* c) {
        size_t la = a ? strlen(a) : 0;            // длина a если не NULL
        size_t lb = b ? strlen(b) : 0;       
        size_t lc = c ? strlen(c) : 0;         
        char* r = (char*)malloc(la + lb + lc + 1);// память под все три + \0
        if (!r) { fprintf(stderr, "out of memory\n"); exit(1); }
        if (a) memcpy(r, a, la);                 
        if (b) memcpy(r + la, b, lb);          
        if (c) memcpy(r + la + lb, c, lc);       
        r[la + lb + lc] = '\0';                 
        return r;                                 
    }

    // Преобразует целое число n в строку 
    static char* make_number(int n) {
        char buf[64];                            
        snprintf(buf, sizeof(buf), "%d", n);     // пишем число в буфер
        return str_dup(buf);                      // копируем в динамическую строку
    }

    // Формирует строку для бинарной операции: left op right
    static char* make_binop(const char* left, const char* op, const char* right) {
        // Добавляем левую скобку и левое выражение: ( + left
        char* lpar = str_cat3("(", left, NULL);
        // Добавляем пробел после левой части: "(left" + " "
        char* mid  = str_cat3(lpar, " ", NULL);
        free(lpar);
        // Добавляем сам оператор: "(left " + op
        char* mid2 = str_cat3(mid, op, NULL);
        free(mid);
        // Добавляем пробел после оператора
        char* mid3 = str_cat3(mid2, " ", NULL);
        free(mid2);
        // Добавляем правую часть и закрывающую скобку
        char* res  = str_cat3(mid3, right, ")");
        free(mid3);
        return res;                               // результат вида a + b
    }

    // Строит строку вида print(expr)
    static char* make_print_single(const char* expr) {
        return str_cat3("print(", expr, ")");
    }

    // Добавляет ещё один аргумент к уже существующему print(...)
    static char* make_print_append(const char* prev, const char* expr) {
        size_t lp = strlen(prev);                 
        // Если строка не заканчивается на ')', возвращаем как есть
        if (lp == 0 || prev[lp-1] != ')')
            return str_dup(prev);

        // Копируем всё, кроме последней скобки ')'
        char* head = (char*)malloc(lp);
        if (!head) { fprintf(stderr, "out of memory\n"); exit(1); }
        memcpy(head, prev, lp-1);
        head[lp-1] = '\0';

        char* tmp = str_cat3(head, ", ", expr);
        free(head);
        char* res = str_cat3(tmp, ")", NULL);
        free(tmp);
        return res;                             
    }

%}

/* типы значений, которые может возвращать правило грамматики */

%union {
    int ival;      
    char* sval;    
}

/* Объявление токенов */

%token INT MAIN RETURN COUT        // ключевые слова языка
%token SHIFT                       // токен для <<
%token EQ NE LE GE                 // == != <= >=
%token AND OR                      // && ||
%token <ival> NUMBER               // NUMBER несёт int в ival
%token <sval> ID                   // ID несёт строку в sval

/* приоритеты и ассоциативность операторов */
%left OR
%left AND
%nonassoc EQ NE
%nonassoc '<' '>' LE GE
%left '+' '-'
%left '*' '/'
%right UMINUS

// Начальный нетерминал грамматики
%start program

// Нетерминалы, которые возвращают строку
%type <sval> expr
%type <sval> cout_stmt

%%  // правила bison

program
    : function
   ;

// Описание функции main: int main() { список операторов }
function
    : INT MAIN '(' ')' '{' stmt_list '}'  
   ;

// Список операторов либо пусто, либо рекурсивно список + оператор
stmt_list
    : /* empty */
    | stmt_list stmt
   ;

// Один оператор объявление, присваивание, return или cout
stmt
    : var_decl ';'
    | assign ';'
    | return_stmt ';'
    // Для cout сначала собираем строку в cout_stmt затем печатаем её
    | cout_stmt ';'   { printf("%s\n", $1); free($1); }
   ;

// Объявление переменной int x; или int x = expr;
var_decl
    // int x;  -> печатаем x = 0
    : INT ID              { printf("%s = 0\n", $2); free($2); }
    // int x = expr; -> печатаем x = <выражение>
    | INT ID '=' expr     { printf("%s = %s\n", $2, $4); free($2); free($4); }
   ;

// Присваивание x = expr;
assign
    : ID '=' expr         { printf("%s = %s\n", $1, $3); free($1); free($3); }
   ;

// Оператор return с выражением или без
return_stmt
    : RETURN expr         { printf("return %s\n", $2); free($2); }
    | RETURN              { printf("return\n"); }
   ;

// Оператор cout << ...;  собираем в строку вида print
cout_stmt
    // Первая часть cout << expr  -> делаем print(expr)
    : COUT SHIFT expr     { $$ = make_print_single($3); free($3); }
    // Продолжение (предыдущий cout_stmt) << expr -> добавляем ещё аргумент
    | cout_stmt SHIFT expr {
            char* tmp = make_print_append($1, $3); // добавляем новый аргумент
            free($1);
            free($3);
            $$ = tmp;                              // возвращаем обновлённую строку
      }
   ;

// Правила для выражений
expr
    // Арифметика 
    : expr '+' expr       { $$ = make_binop($1, "+", $3); free($1); free($3); }
    | expr '-' expr       { $$ = make_binop($1, "-", $3); free($1); free($3); }
    | expr '*' expr       { $$ = make_binop($1, "*", $3); free($1); free($3); }
    | expr '/' expr       { $$ = make_binop($1, "/", $3); free($1); free($3); }

    // Сравнения 
    | expr '<' expr       { $$ = make_binop($1, "<", $3); free($1); free($3); }
    | expr '>' expr       { $$ = make_binop($1, ">", $3); free($1); free($3); }
    | expr LE expr        { $$ = make_binop($1, "<=", $3); free($1); free($3); }
    | expr GE expr        { $$ = make_binop($1, ">=", $3); free($1); free($3); }
    | expr EQ expr        { $$ = make_binop($1, "==", $3); free($1); free($3); }
    | expr NE expr        { $$ = make_binop($1, "!=", $3); free($1); free($3); }

    // Логические операции
    | expr AND expr       { $$ = make_binop($1, "and", $3); free($1); free($3); }
    | expr OR expr        { $$ = make_binop($1, "or",  $3); free($1); free($3); }

    // Унарный минус -expr -> (0 - expr)
    | '-' expr %prec UMINUS {
            char* zero = make_number(0);          
            $$ = make_binop(zero, "-", $2);      
            free(zero);
            free($2);
      }

    // Скобки просто передаём вложенное выражение
    | '(' expr ')'        { $$ = $2; }
    // Число превращаем int в строку
    | NUMBER              { $$ = make_number($1); }
    // Идентификатор копируем строку из лексера
    | ID                  { $$ = str_dup($1); free($1); }
    ;

%%

// Функция, которую вызывает bison при ошибке разбора
void yyerror(char *s) {
    fprintf(stderr, "Error: %s\n", s);
}

// Точка входа запускаем парсер
int main() {
    return yyparse();
}