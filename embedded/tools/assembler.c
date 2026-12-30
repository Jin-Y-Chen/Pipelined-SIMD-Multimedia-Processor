/* 25-bit MMU assembler: v1_mmu_core, v2_mmu_USART, v3_mmu_branch.
   gcc -std=c11 -O2 assembler.c -o assembler
   ./assembler ../src/main.asm ../build/main.txt */

#include <ctype.h>
#include <errno.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define INSTR_WIDTH 25
#define MAX_LINE    512
#define MAX_INSTR   256
#define MAX_LABELS  128
#define MAX_OPS     8
#define MAX_TOK     64

enum {
    K_R4, K_RSI, K_SHRHI, K_MLHUC, K_LDI, K_NOP, K_BRANCH, K_JMP
};

static const struct {
    const char *name;
    int kind;
    int code;
} ISA[] = {
    {"SIMAL", K_R4, 0}, {"SIMAH", K_R4, 1}, {"SIMSL", K_R4, 2}, {"SIMSH", K_R4, 3},
    {"SLMAL", K_R4, 4}, {"SLMAH", K_R4, 5}, {"SLMSL", K_R4, 6}, {"SLMSH", K_R4, 7},
    {"SHRHI", K_SHRHI, 1},
    {"AU",    K_RSI, 2}, {"CNT1H", K_RSI, 3}, {"AHS",  K_RSI, 4},
    {"OR",    K_RSI, 5}, {"BCW",   K_RSI, 6}, {"MAXWS", K_RSI, 7},
    {"MINWS", K_RSI, 8}, {"MLHU",  K_RSI, 9},
    {"MLHUC", K_MLHUC, 10},
    {"AND",   K_RSI, 11}, {"CLZW", K_RSI, 12}, {"ROTW", K_RSI, 13},
    {"SFWU",  K_RSI, 14}, {"SFHS", K_RSI, 15},
    {"LDI",   K_LDI, 0}, {"NOP", K_NOP, 0},
    {"BEQ",   K_BRANCH, 8}, {"BNEQ", K_BRANCH, 9},
    {"BGT",   K_BRANCH, 10}, {"BLT", K_BRANCH, 11},
    {"JMP",   K_JMP, 12},
};

struct Line {
    int lineno, nops;
    char label[MAX_TOK], mnemonic[MAX_TOK];
    char ops[MAX_OPS][MAX_TOK];
};

struct Label { char name[MAX_TOK]; int pc; };

static void set_field(uint32_t *w, int msb, int lsb, uint32_t v)
{
    uint32_t mask = (1u << (msb - lsb + 1)) - 1u;
    *w |= (v & mask) << lsb;
}

static void set_type(uint32_t *w, int t) { set_field(w, 24, 23, (uint32_t)t); }

static char *trim(char *s)
{
    while (isspace((unsigned char)*s)) s++;
    if (!*s) return s;
    char *e = s + strlen(s) - 1;
    while (e > s && isspace((unsigned char)*e)) *e-- = '\0';
    return s;
}

static void to_upper(char *s)
{
    for (; *s; s++) *s = (char)toupper((unsigned char)*s);
}

static int reg_index(const char *s)
{
    if (!s || (s[0] != 'r' && s[0] != 'R')) return -1;
    char *end;
    long idx = strtol(s + 1, &end, 10);
    if (end == s + 1 || *end || idx < 0 || idx > 31) return -1;
    return (int)idx;
}

static int parse_imm(const char *tok, long long *out)
{
    if (tok[0] == '#') tok++;
    errno = 0;
    char *end;
    int base = (tok[0] == '0' && (tok[1] == 'x' || tok[1] == 'X')) ? 16 : 0;
    long long v = strtoll(tok, &end, base);
    if (errno || end == tok || *end) return 0;
    *out = v;
    return 1;
}

static int find_isa(const char *name)
{
    for (size_t i = 0; i < sizeof ISA / sizeof ISA[0]; i++)
        if (strcmp(ISA[i].name, name) == 0) return (int)i;
    return -1;
}

static int find_label(const struct Label *labs, int n, const char *name)
{
    for (int i = 0; i < n; i++)
        if (strcmp(labs[i].name, name) == 0) return i;
    return -1;
}

static int split_ops(char *s, char ops[][MAX_TOK], int max_ops)
{
    int n = 0;
    char *p = s;
    while (*p && n < max_ops) {
        char *comma = strchr(p, ',');
        if (comma) *comma = '\0';
        char *t = trim(p);
        if (*t) {
            strncpy(ops[n], t, MAX_TOK - 1);
            ops[n][MAX_TOK - 1] = '\0';
            n++;
        }
        if (!comma) break;
        p = comma + 1;
    }
    return n;
}

static int rel_imm(const char *tok, const struct Label *labs, int nlab,
                   int pc, long long *out, char *err, size_t errsz)
{
    if (parse_imm(tok, out)) {
        /* ok */
    } else {
        int i = find_label(labs, nlab, tok);
        if (i < 0) {
            snprintf(err, errsz, "unknown label '%s'", tok);
            return 0;
        }
        *out = labs[i].pc - pc;
    }
    if (*out < -256 || *out > 255) {
        snprintf(err, errsz, "imm9 out of range");
        return 0;
    }
    return 1;
}

static int encode(const struct Line *L, const struct Label *labs, int nlab,
                  int pc, uint32_t *instr, char *err, size_t errsz)
{
    char mnem[MAX_TOK];
    strncpy(mnem, L->mnemonic, MAX_TOK - 1);
    mnem[MAX_TOK - 1] = '\0';
    to_upper(mnem);

    int id = find_isa(mnem);
    if (id < 0) {
        snprintf(err, errsz, "unknown '%s'", L->mnemonic);
        return 0;
    }

    int kind = ISA[id].kind, code = ISA[id].code;
    uint32_t w = 0;
    int rs3, rs2, rs1, rd;
    long long imm, idx;

    switch (kind) {
    case K_R4:
        if (L->nops != 4) { snprintf(err, errsz, "R4: rs3, rs2, rs1, rd"); return 0; }
        rs3 = reg_index(L->ops[0]); rs2 = reg_index(L->ops[1]);
        rs1 = reg_index(L->ops[2]); rd  = reg_index(L->ops[3]);
        if (rs3 < 0 || rs2 < 0 || rs1 < 0 || rd < 0) { snprintf(err, errsz, "bad reg"); return 0; }
        set_type(&w, 2);
        set_field(&w, 22, 20, (uint32_t)code);
        set_field(&w, 19, 15, (uint32_t)rs3);
        set_field(&w, 14, 10, (uint32_t)rs2);
        set_field(&w, 9, 5, (uint32_t)rs1);
        set_field(&w, 4, 0, (uint32_t)rd);
        break;
    case K_RSI:
        if (L->nops != 3) { snprintf(err, errsz, "RSI: rs2, rs1, rd"); return 0; }
        rs2 = reg_index(L->ops[0]); rs1 = reg_index(L->ops[1]); rd = reg_index(L->ops[2]);
        if (rs2 < 0 || rs1 < 0 || rd < 0) { snprintf(err, errsz, "bad reg"); return 0; }
        set_type(&w, 3);
        set_field(&w, 18, 15, (uint32_t)code);
        set_field(&w, 14, 10, (uint32_t)rs2);
        set_field(&w, 9, 5, (uint32_t)rs1);
        set_field(&w, 4, 0, (uint32_t)rd);
        break;
    case K_SHRHI:
        if (L->nops != 3) { snprintf(err, errsz, "SHRHI: imm, rs1, rd"); return 0; }
        if (!parse_imm(L->ops[0], &imm) || imm < 0 || imm > 15) {
            snprintf(err, errsz, "SHRHI imm 0..15"); return 0;
        }
        rs1 = reg_index(L->ops[1]); rd = reg_index(L->ops[2]);
        if (rs1 < 0 || rd < 0) { snprintf(err, errsz, "bad reg"); return 0; }
        set_type(&w, 3);
        set_field(&w, 18, 15, (uint32_t)code);
        set_field(&w, 13, 10, (uint32_t)imm);
        set_field(&w, 9, 5, (uint32_t)rs1);
        set_field(&w, 4, 0, (uint32_t)rd);
        break;
    case K_MLHUC:
        if (L->nops != 3) { snprintf(err, errsz, "MLHUC: imm, rs1, rd"); return 0; }
        if (!parse_imm(L->ops[0], &imm) || imm < 0 || imm > 31) {
            snprintf(err, errsz, "MLHUC imm 0..31"); return 0;
        }
        rs1 = reg_index(L->ops[1]); rd = reg_index(L->ops[2]);
        if (rs1 < 0 || rd < 0) { snprintf(err, errsz, "bad reg"); return 0; }
        set_type(&w, 3);
        set_field(&w, 18, 15, (uint32_t)code);
        set_field(&w, 14, 10, (uint32_t)imm);
        set_field(&w, 9, 5, (uint32_t)rs1);
        set_field(&w, 4, 0, (uint32_t)rd);
        break;
    case K_LDI:
        if (L->nops != 3) { snprintf(err, errsz, "LDI: rd, index(0..7), imm"); return 0; }
        rd = reg_index(L->ops[0]);
        if (rd < 0) { snprintf(err, errsz, "bad rd"); return 0; }
        if (!parse_imm(L->ops[1], &idx) || idx < 0 || idx > 7) {
            snprintf(err, errsz, "LDI index 0..7"); return 0;
        }
        if (!parse_imm(L->ops[2], &imm) || imm < 0 || imm > 0xFFFF) {
            snprintf(err, errsz, "LDI imm 0..0xFFFF"); return 0;
        }
        set_type(&w, code);
        set_field(&w, 23, 21, (uint32_t)idx);
        set_field(&w, 20, 5, (uint32_t)imm);
        set_field(&w, 4, 0, (uint32_t)rd);
        break;
    case K_NOP:
        set_type(&w, 3);
        set_field(&w, 18, 15, 0);
        break;
    case K_BRANCH:
        if (L->nops != 3) { snprintf(err, errsz, "BRANCH rs2, rs1, imm"); return 0; }
        rs2 = reg_index(L->ops[0]); rs1 = reg_index(L->ops[1]);
        if (rs2 < 0 || rs1 < 0) { snprintf(err, errsz, "bad reg"); return 0; }
        if (!rel_imm(L->ops[2], labs, nlab, pc, &imm, err, errsz)) return 0;
        set_type(&w, 3);
        set_field(&w, 22, 19, (uint32_t)code);
        set_field(&w, 18, 10, (uint32_t)(imm & 0x1FF));
        set_field(&w, 9, 5, (uint32_t)rs2);
        set_field(&w, 4, 0, (uint32_t)rs1);
        break;
    case K_JMP:
        if (L->nops != 1) { snprintf(err, errsz, "JMP imm"); return 0; }
        if (!rel_imm(L->ops[0], labs, nlab, pc, &imm, err, errsz)) return 0;
        set_type(&w, 3);
        set_field(&w, 22, 19, (uint32_t)code);
        set_field(&w, 18, 10, (uint32_t)(imm & 0x1FF));
        break;
    default:
        snprintf(err, errsz, "internal");
        return 0;
    }

    *instr = w & ((1u << INSTR_WIDTH) - 1);
    return 1;
}

int main(int argc, char **argv)
{
    if (argc < 3) {
        fprintf(stderr, "Usage: assembler input.asm output.txt\n");
        return 1;
    }

    FILE *in = fopen(argv[1], "r");
    if (!in) { fprintf(stderr, "Cannot open %s\n", argv[1]); return 1; }

    struct Line program[MAX_INSTR];
    int nprog = 0;
    char buf[MAX_LINE];
    int lineno = 0;

    while (fgets(buf, sizeof buf, in)) {
        lineno++;
        char *s = trim(buf);
        if (!*s) continue;
        char *cpos = strstr(s, "//");
        if (cpos) *cpos = '\0';
        cpos = strchr(s, ';');
        if (cpos) *cpos = '\0';
        s = trim(s);
        if (!*s) continue;

        if (nprog >= MAX_INSTR) {
            fprintf(stderr, "Line %d: too many instructions\n", lineno);
            fclose(in);
            return 1;
        }

        struct Line *L = &program[nprog++];
        memset(L, 0, sizeof *L);
        L->lineno = lineno;

        char *colon = strchr(s, ':');
        if (colon) {
            *colon = '\0';
            strncpy(L->label, trim(s), MAX_TOK - 1);
            s = trim(colon + 1);
        }

        if (*s) {
            char *sp = s;
            while (*sp && !isspace((unsigned char)*sp)) sp++;
            if (*sp) { *sp++ = '\0'; }
            strncpy(L->mnemonic, s, MAX_TOK - 1);
            L->nops = split_ops(trim(sp), L->ops, MAX_OPS);
        }
    }
    fclose(in);

    struct Label labels[MAX_LABELS];
    int nlab = 0, pc = 0;
    for (int i = 0; i < nprog; i++) {
        if (program[i].label[0]) {
            if (find_label(labels, nlab, program[i].label) >= 0) {
                fprintf(stderr, "Line %d: duplicate label '%s'\n",
                        program[i].lineno, program[i].label);
                return 5;
            }
            if (nlab >= MAX_LABELS) {
                fprintf(stderr, "too many labels\n");
                return 5;
            }
            strncpy(labels[nlab].name, program[i].label, MAX_TOK - 1);
            labels[nlab].pc = pc;
            nlab++;
        }
        if (program[i].mnemonic[0]) pc++;
    }

    FILE *out = fopen(argv[2], "w");
    if (!out) { fprintf(stderr, "Cannot open %s for writing\n", argv[2]); return 4; }

    int current_pc = 0, nout = 0;
    for (int i = 0; i < nprog; i++) {
        if (!program[i].mnemonic[0]) continue;
        uint32_t instr;
        char err[128];
        if (!encode(&program[i], labels, nlab, current_pc, &instr, err, sizeof err)) {
            fprintf(stderr, "Line %d: %s\n", program[i].lineno, err);
            fclose(out);
            return err[0] == 'u' && strstr(err, "unknown '") ? 2 : 3;
        }
        for (int b = INSTR_WIDTH - 1; b >= 0; --b)
            fputc(((instr >> b) & 1) ? '1' : '0', out);
        fputc('\n', out);
        current_pc++;
        nout++;
    }
    fputs("0000000000000000000000000\n", out);
    fclose(out);

    printf("Assembled %d instructions to %s\n", nout, argv[2]);
    return 0;
}
