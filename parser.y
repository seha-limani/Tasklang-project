%{
/*
 * TaskLang++ Parser  (Bison / YACC)
 * LALR(1) grammar with semantic actions.
 */

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define MAX_TASKS   100
#define MAX_DEPS    20
#define MAX_NAME    256

extern int  line_num;
extern int  yylex(void);
extern FILE *yyin;

void yyerror(const char *s);

typedef struct {
    char name[MAX_NAME];
    char script[MAX_NAME];
    char schedule[MAX_NAME];
    char depends_on[MAX_DEPS][MAX_NAME];
    int  dep_count;
    char condition[64];
    int  visited;
    int  rec_stack;
} Task;

static Task  tasks[MAX_TASKS];
static int   task_count   = 0;
static Task *current_task = NULL;

static int   find_task(const char *name);
static int   dfs_cycle(int idx);
static void  check_circular_dependencies(void);
static void  execute_tasks(void);
static char *strip_quotes(const char *s);

int parse_error = 0;
%}

%union {
    char *str;
}

%token TASK RUN EVERY DAY WEEK AT AFTER BEFORE IF ON DEPENDS SUCCESS FAILURE
%token LBRACE RBRACE
%token <str> IDENTIFIER STRING TIME DAY_NAME

%type <str> condition_val

%define parse.error verbose

%%

/* ─── Top-level program ─── */
program
    : task_list
    ;

task_list
    : task
    | task_list task
    ;

/* ─── Task: TASK name { run_stmt  optional_stmts } ─── */
task
    : TASK IDENTIFIER LBRACE
      {
          if (task_count >= MAX_TASKS) {
              yyerror("Too many tasks");
              YYABORT;
          }

          current_task = &tasks[task_count++];
          memset(current_task, 0, sizeof(Task));

          strncpy(current_task->name, $2, MAX_NAME - 1);
          
            for (int i = 0; i < task_count - 1; i++) {
              if (strcmp(tasks[i].name, current_task->name) == 0) {
                  yyerror("Duplicate task name");
              }
          }

          free($2);
      }
      run_stmt optional_stmt_list RBRACE
       {
          if (current_task->script[0] == '\0') {
              yyerror("TASK missing RUN statement");
          }
       }
      | TASK IDENTIFIER LBRACE error RBRACE
      {
          yyerror("Invalid task — skipped");
          yyerrok;
      }
    ;
/* RUN is mandatory and must be first inside a task body */
run_stmt
    : RUN STRING
        {
            char *s = strip_quotes($2);
            strncpy(current_task->script, s, MAX_NAME - 1);
            free($2);
        }
    ;

/* Zero or more optional statements after RUN */
optional_stmt_list
    : /* empty */
    | optional_stmt_list optional_stmt
    ;

optional_stmt
    : schedule_stmt
    | dependency_stmt
    | condition_stmt
    | error
        {
            yyerror("Invalid statement inside task (expected schedule / dependency / condition)");
            yyerrok;
        }
    ;

/* ─── Schedule ─── */
schedule_stmt
    : EVERY DAY AT TIME
        {
            snprintf(current_task->schedule, MAX_NAME, "EVERY DAY AT %s", $4);
            free($4);
        }
    | EVERY WEEK ON DAY_NAME AT TIME
        {
            snprintf(current_task->schedule, MAX_NAME, "EVERY WEEK ON %s AT %s", $4, $6);
            free($4); free($6);
        }
    | AT TIME
        {
            snprintf(current_task->schedule, MAX_NAME, "AT %s", $2);
            free($2);
        }
    ;

/* ─── Dependencies ─── */
dependency_stmt
    : AFTER IDENTIFIER
        {
       
         if (find_task($2) == -1) {
                   printf("[WARNING] Dependency '%s' not defined\n", $2);
                }
            if (current_task->dep_count < MAX_DEPS) {
                strncpy(current_task->depends_on[current_task->dep_count++], $2, MAX_NAME - 1);
            }
            free($2);
        }
    | BEFORE IDENTIFIER
        { free($2); }
    | DEPENDS ON IDENTIFIER
        {  
             if (find_task($3) == -1) {
                  printf("[WARNING] Dependency '%s' not defined\n", $3);
                      }
            if (current_task->dep_count < MAX_DEPS) {
                strncpy(current_task->depends_on[current_task->dep_count++], $3, MAX_NAME - 1);
            }
            free($3);
        }
    ;

/* ─── Condition ─── */
condition_stmt
    : IF condition_val
        {
            strncpy(current_task->condition, $2, 63);
            free($2);
        }
    ;

condition_val
    : SUCCESS   { $$ = strdup("success"); }
    | FAILURE   { $$ = strdup("failure"); }
    ;

%%

/* ─── Helpers ─── */

void yyerror(const char *s) {

    parse_error = 1;
    fprintf(stderr, "\n[PARSE ERROR] Line %d: %s\n", line_num, s);
}

static char *strip_quotes(const char *s) {
    int len = strlen(s);

    if (len >= 2 && s[0] == '"' && s[len - 1] == '"') {
        char *buf = (char *)malloc(len - 1);
        strncpy(buf, s + 1, len - 2);
        buf[len - 2] = '\0';
        return buf;
    }

    return strdup(s);
}


static int find_task(const char *name) {
    for (int i = 0; i < task_count; i++)
        if (strcmp(tasks[i].name, name) == 0) return i;
    return -1;
}

static int dfs_cycle(int idx) {
    tasks[idx].visited = tasks[idx].rec_stack = 1;
    for (int d = 0; d < tasks[idx].dep_count; d++) {
        int dep = find_task(tasks[idx].depends_on[d]);
        if (dep < 0) continue;
        if (!tasks[dep].visited && dfs_cycle(dep)) return 1;
        else if (tasks[dep].rec_stack)              return 1;
    }
    tasks[idx].rec_stack = 0;
    return 0;
}

static void check_circular_dependencies(void) {
    for (int i = 0; i < task_count; i++)
        tasks[i].visited = tasks[i].rec_stack = 0;

    
    for (int i = 0; i < task_count; i++) {
        if (!tasks[i].visited && dfs_cycle(i)) {
            fprintf(stderr,
                "[WARNING] Circular dependency detected involving task '%s'!\n",
                tasks[i].name);
           
        }
    }
   
}

static void execute_tasks(void) {
    int executed[MAX_TASKS] = {0};
    int total = 0, pass;

    printf("--- EXECUTION START ---\n\n");
    printf("\n[INFO] Resolving execution order...\n\n");
    do {
        pass = 0;
        for (int i = 0; i < task_count; i++) {
            if (executed[i]) continue;
            int ok = 1;
            for (int d = 0; d < tasks[i].dep_count; d++) {
                int di = find_task(tasks[i].depends_on[d]);
                if (di >= 0 && !executed[di]) { ok = 0; break; }
            }
            if (ok) {
                printf("Executing Task: %s\n", tasks[i].name);
                printf("  Script: \"%s\"\n",   tasks[i].script);
                printf("  Schedule: %s\n",
                       tasks[i].schedule[0] ? tasks[i].schedule : "(none)");
                for (int d = 0; d < tasks[i].dep_count; d++)
                    printf("  Depends on: %s\n", tasks[i].depends_on[d]);
                if (tasks[i].condition[0])
                    printf("  Condition: %s\n", tasks[i].condition);
                printf("\n");
                executed[i] = 1; total++; pass = 1;
            }
        }
    } while (pass && total < task_count);

    for (int i = 0; i < task_count; i++)
        if (!executed[i])
            fprintf(stderr,
                "[WARNING] Task '%s' skipped – circular/unresolved dependency.\n",
                tasks[i].name);

    printf("--- EXECUTION COMPLETE ---\n");
}

/* ─── main ─── */
int main(int argc, char *argv[]) {
    if (argc > 1) {
        yyin = fopen(argv[1], "r");

        if (!yyin) {
            fprintf(stderr, "Cannot open file: %s\n", argv[1]);
            return 1;
        }
    }

    printf("Parsing TaskLang++ input...\n\n");

    yyparse();

    if (parse_error) {
        printf("\n[FAILURE] Parsing failed.\n");
        return 1;
    }

    printf("\n[SUCCESS] Parsing completed successfully.\n");

    check_circular_dependencies();
    execute_tasks();

    return 0;
}
