/*
 * astro.c
 *
 * ТАМАГОЧИ: приложение .elf — «Астероиды». Корабль в невесомости, камни
 * раскалываются на части, волны всё плотнее.
 * ВЛЕВО/ВПРАВО — поворот, ВВЕРХ — тяга, ВВОД — выстрел, ВНИЗ — прыжок в
 * случайное место, НАЗАД — выход. Рекорд — /APPS/astro.dat.
 * Показывает: float и синусы без libc (kd_math.h), десятки объектов при 40 кадрах/с,
 * перерисовку без мерцания (стираем только старые контуры), частицы, звук.
 *
 *  Created on: Nov 13, 2026
 *      Author: MIF
 */
#include "kd.h"
#include "kd_math.h"

KD_APP("АСТЕРОИДЫ");

#define FRAME_MS    25U
#define MAX_ROCKS   28
#define MAX_SHOTS   6
#define MAX_PARTS   48
#define ROCK_VERTS  9
#define HUD_H       13
#define REC_PATH    "/APPS/astro.dat"

typedef struct { float x, y, vx, vy; int16_t life; } Shot;
typedef struct { float x, y, vx, vy; int16_t life; uint16_t col; } Part;
typedef struct {
    float x, y, vx, vy, a, va;
    uint8_t size, alive;                /* size 3 — большой, 1 — мелкий */
    int8_t  jag[ROCK_VERTS];            /* неровность контура */
    int16_t px[ROCK_VERTS], py[ROCK_VERTS];   /* как нарисован (для стирания) */
    uint8_t drawn;
} Rock;

typedef struct {
    int16_t w, h;
    float x, y, vx, vy, a;
    int16_t sx[4], sy[4]; uint8_t sdrawn, flame_drawn;   /* контур корабля на экране */
    int16_t inv;                        /* неуязвимость после появления, кадров */
    uint8_t lives, wave, thrust;
    uint32_t score, best;
    Rock rock[MAX_ROCKS];
    Shot shot[MAX_SHOTS];
    Part part[MAX_PARTS];
    uint32_t hud_score; uint8_t hud_lives, hud_wave; uint8_t hud_dirty;
} Game;

static Game *g;

static float Rnd(float lo, float hi) { return lo + (hi - lo) * (float)(kd->random() % 10000U) / 10000.0f; }
static float Radius(uint8_t s) { return s == 3 ? 15.0f : s == 2 ? 9.0f : 5.0f; }

static void Wrap(float *x, float *y)
{
    if (*x < 0) *x += (float)g->w; else if (*x >= (float)g->w) *x -= (float)g->w;
    if (*y < HUD_H) *y += (float)(g->h - HUD_H); else if (*y >= (float)g->h) *y -= (float)(g->h - HUD_H);
}

/* линия с отсечением по полю (камни у края не рисуются через HUD) */
static void Line(int16_t x1, int16_t y1, int16_t x2, int16_t y2, uint16_t c)
{
    if (y1 < HUD_H || y2 < HUD_H || y1 >= g->h || y2 >= g->h || x1 < 0 || x2 < 0 || x1 >= g->w || x2 >= g->w) return;
    kd->line(x1, y1, x2, y2, c);
}

static void Poly(const int16_t *x, const int16_t *y, int n, uint16_t c)
{
    for (int i = 0; i < n; i++) { int j = (i + 1) % n; Line(x[i], y[i], x[j], y[j], c); }
}

/* ---------- камни ---------- */
static void Rock_Spawn(float x, float y, uint8_t size, float speed)
{
    for (int i = 0; i < MAX_ROCKS; i++) {
        Rock *r = &g->rock[i];
        if (r->alive) continue;
        memset(r, 0, sizeof(*r));
        float dir = Rnd(0, KD_2PI);
        r->x = x; r->y = y; r->size = size; r->alive = 1;
        r->vx = kd_cosf(dir) * speed; r->vy = kd_sinf(dir) * speed;
        r->a = Rnd(0, KD_2PI); r->va = Rnd(-0.06f, 0.06f);
        for (int k = 0; k < ROCK_VERTS; k++) r->jag[k] = (int8_t)(kd->random() % 7U) - 3;
        return;
    }
}

static void Wave_Start(void)
{
    g->wave++;
    int n = 2 + g->wave;
    if (n > 8) n = 8;
    for (int i = 0; i < n; i++) {
        float x, y;
        do { x = Rnd(0, (float)g->w); y = Rnd(HUD_H, (float)g->h); }
        while (kd_absf(x - g->x) < 60 && kd_absf(y - g->y) < 40);      /* не прямо на корабль */
        Rock_Spawn(x, y, 3, Rnd(0.4f, 0.7f) + 0.08f * (float)g->wave);
    }
    g->hud_dirty = 1;
}

static void Rock_Draw(Rock *r, uint16_t c)
{
    float rad = Radius(r->size);
    for (int k = 0; k < ROCK_VERTS; k++) {
        float an = r->a + (float)k * (KD_2PI / ROCK_VERTS);
        float rr = rad + (float)r->jag[k] * rad / 10.0f;
        r->px[k] = (int16_t)(r->x + kd_cosf(an) * rr);
        r->py[k] = (int16_t)(r->y + kd_sinf(an) * rr);
    }
    Poly(r->px, r->py, ROCK_VERTS, c);
    r->drawn = 1;
}

/* ---------- частицы ---------- */
static void Burst(float x, float y, int n, uint16_t col)
{
    for (int i = 0; i < MAX_PARTS && n > 0; i++) {
        Part *p = &g->part[i];
        if (p->life > 0) continue;
        float d = Rnd(0, KD_2PI), s = Rnd(0.5f, 2.5f);
        p->x = x; p->y = y; p->vx = kd_cosf(d) * s; p->vy = kd_sinf(d) * s;
        p->life = (int16_t)(10 + kd->random() % 20U); p->col = col;
        n--;
    }
}

/* ---------- корабль ---------- */
static void Ship_Shape(int16_t *x, int16_t *y)
{
    float c = kd_cosf(g->a), s = kd_sinf(g->a);
    static const float fx[4] = { 9, -6, -3, -6 }, fy[4] = { 0, -6, 0, 6 };
    for (int i = 0; i < 4; i++) {
        x[i] = (int16_t)(g->x + fx[i] * c - fy[i] * s);
        y[i] = (int16_t)(g->y + fx[i] * s + fy[i] * c);
    }
}

static void Ship_Erase(void)
{
    if (g->sdrawn) Poly(g->sx, g->sy, 4, KD_BLACK);
    g->sdrawn = 0;
}

static int16_t fl_x[3], fl_y[3];
static void Flame(uint16_t col)
{
    if (col == KD_BLACK) { if (g->flame_drawn) Poly(fl_x, fl_y, 3, KD_BLACK); g->flame_drawn = 0; return; }
    float c = kd_cosf(g->a), s = kd_sinf(g->a);
    float len = 8.0f + (float)(kd->random() % 5U);
    float fx[3] = { -4, -4 - len, -4 }, fy[3] = { -3, 0, 3 };
    for (int i = 0; i < 3; i++) {
        fl_x[i] = (int16_t)(g->x + fx[i] * c - fy[i] * s);
        fl_y[i] = (int16_t)(g->y + fx[i] * s + fy[i] * c);
    }
    Poly(fl_x, fl_y, 3, col);
    g->flame_drawn = 1;
}

static void Ship_Reset(void)
{
    g->x = (float)(g->w / 2); g->y = (float)((g->h + HUD_H) / 2);
    g->vx = g->vy = 0; g->a = -KD_PI / 2; g->inv = 90;
}

/* ---------- HUD и рекорд ---------- */
static void Hud(void)
{
    if (!g->hud_dirty && g->hud_score == g->score && g->hud_lives == g->lives && g->hud_wave == g->wave) return;
    char s[64];
    g->hud_score = g->score; g->hud_lives = g->lives; g->hud_wave = g->wave; g->hud_dirty = 0;
    kd->fill_rect(0, 0, g->w, HUD_H - 1, KD_RGB(10, 14, 30));
    kd->snprintf(s, sizeof(s), "ОЧКИ %lu   ВОЛНА %u   РЕКОРД %lu", (unsigned long)g->score, g->wave, (unsigned long)g->best);
    kd->text(4, 2, s, KD_YELLOW, KD_TRANSPARENT, KD_FONT_SMALL);
    for (int i = 0; i < g->lives; i++) {                    /* жизни — маленькие корабли справа */
        int16_t x = (int16_t)(g->w - 12 - i * 12);
        kd->triangle(x, 2, (int16_t)(x - 4), 10, (int16_t)(x + 4), 10, KD_CYAN, 0);
    }
    kd->line(0, HUD_H - 1, g->w - 1, HUD_H - 1, KD_RGB(40, 60, 110));
}

static uint32_t Best_Load(void)
{
    uint32_t v = 0; int fd = kd->fopen(REC_PATH, KD_FILE_READ);
    if (fd >= 0) { if (kd->fread(fd, &v, 4) != 4) v = 0; kd->fclose(fd); }
    return v;
}
static void Best_Save(uint32_t v)
{
    int fd = kd->fopen(REC_PATH, KD_FILE_WRITE);
    if (fd >= 0) { kd->fwrite(fd, &v, 4); kd->fclose(fd); }
}

static void Center(int16_t y, const char *s, uint16_t c, uint8_t f)
{
    kd->text((int16_t)((g->w - kd->text_width(s, f)) / 2), y, s, c, KD_TRANSPARENT, f);
}

/* ---------- кадр ---------- */
static int Frame(void)            /* 0 — корабль разбит, жизней нет */
{
    /* стереть старое */
    Ship_Erase(); Flame(KD_BLACK);
    for (int i = 0; i < MAX_ROCKS; i++) { Rock *r = &g->rock[i]; if (r->drawn) { Poly(r->px, r->py, ROCK_VERTS, KD_BLACK); r->drawn = 0; } }
    for (int i = 0; i < MAX_SHOTS; i++) { Shot *s = &g->shot[i]; if (s->life > 0) kd->fill_rect((int16_t)s->x - 1, (int16_t)s->y - 1, 2, 2, KD_BLACK); }
    for (int i = 0; i < MAX_PARTS; i++) { Part *p = &g->part[i]; if (p->life > 0 && p->y >= HUD_H) kd->pixel((int16_t)p->x, (int16_t)p->y, KD_BLACK); }

    /* управление */
    if (kd->btn_held(KD_BTN_LEFT))  g->a -= 0.11f;
    if (kd->btn_held(KD_BTN_RIGHT)) g->a += 0.11f;
    g->thrust = (uint8_t)kd->btn_held(KD_BTN_UP);
    if (g->thrust) { g->vx += kd_cosf(g->a) * 0.12f; g->vy += kd_sinf(g->a) * 0.12f; }
    float sp = kd_sqrtf(g->vx * g->vx + g->vy * g->vy);
    if (sp > 3.5f) { g->vx *= 3.5f / sp; g->vy *= 3.5f / sp; }
    g->vx *= 0.992f; g->vy *= 0.992f;
    if (kd->btn_pressed(KD_BTN_OK)) {
        for (int i = 0; i < MAX_SHOTS; i++) {
            Shot *s = &g->shot[i];
            if (s->life > 0) continue;
            s->x = g->x + kd_cosf(g->a) * 9; s->y = g->y + kd_sinf(g->a) * 9;
            s->vx = g->vx + kd_cosf(g->a) * 4.5f; s->vy = g->vy + kd_sinf(g->a) * 4.5f;
            s->life = 34; kd->tone(1800, 12);
            break;
        }
    }
    if (kd->btn_pressed(KD_BTN_DOWN)) {                       /* прыжок: опасно, но спасает */
        Burst(g->x, g->y, 10, KD_MAGENTA);
        g->x = Rnd(10, (float)g->w - 10); g->y = Rnd(HUD_H + 10, (float)g->h - 10); g->vx = g->vy = 0;
        kd->tone(300, 60);
    }

    /* движение */
    g->x += g->vx; g->y += g->vy; Wrap(&g->x, &g->y);
    if (g->inv > 0) g->inv--;
    int rocks = 0;
    for (int i = 0; i < MAX_ROCKS; i++) {
        Rock *r = &g->rock[i];
        if (!r->alive) continue;
        rocks++;
        r->x += r->vx; r->y += r->vy; r->a += r->va; Wrap(&r->x, &r->y);
    }
    for (int i = 0; i < MAX_SHOTS; i++) {
        Shot *s = &g->shot[i];
        if (s->life <= 0) continue;
        s->x += s->vx; s->y += s->vy; Wrap(&s->x, &s->y); s->life--;
        for (int k = 0; k < MAX_ROCKS; k++) {                  /* попадание */
            Rock *r = &g->rock[k];
            if (!r->alive) continue;
            float dx = s->x - r->x, dy = s->y - r->y, rad = Radius(r->size) + 1;
            if (dx * dx + dy * dy > rad * rad) continue;
            s->life = 0; r->alive = 0;
            g->score += r->size == 3 ? 20 : r->size == 2 ? 50 : 100;
            Burst(r->x, r->y, 6 + r->size * 4, r->size == 1 ? KD_YELLOW : KD_RGB(200, 160, 120));
            kd->tone((uint16_t)(140 + 120 * (3 - r->size)), 40);
            if (r->size > 1) for (int n = 0; n < 2; n++) Rock_Spawn(r->x, r->y, (uint8_t)(r->size - 1), Rnd(0.8f, 1.5f) + 0.05f * (float)g->wave);
            break;
        }
    }
    for (int i = 0; i < MAX_PARTS; i++) {
        Part *p = &g->part[i];
        if (p->life <= 0) continue;
        p->x += p->vx; p->y += p->vy; p->vx *= 0.95f; p->vy *= 0.95f; p->life--;
        if (p->x < 0 || p->x >= (float)g->w || p->y < HUD_H || p->y >= (float)g->h) p->life = 0;
    }

    /* столкновение корабля */
    if (g->inv == 0) {
        for (int k = 0; k < MAX_ROCKS; k++) {
            Rock *r = &g->rock[k];
            if (!r->alive) continue;
            float dx = g->x - r->x, dy = g->y - r->y, rad = Radius(r->size) + 4;
            if (dx * dx + dy * dy > rad * rad) continue;
            Burst(g->x, g->y, 30, KD_CYAN);
            kd->sound(KD_SND_ERROR);
            if (g->lives) g->lives--;
            if (!g->lives) return 0;
            Ship_Reset();
            break;
        }
    }
    if (!rocks) Wave_Start();

    /* нарисовать новое */
    for (int i = 0; i < MAX_PARTS; i++) { Part *p = &g->part[i]; if (p->life > 0) kd->pixel((int16_t)p->x, (int16_t)p->y, p->col); }
    for (int i = 0; i < MAX_ROCKS; i++) { Rock *r = &g->rock[i]; if (r->alive) Rock_Draw(r, r->size == 1 ? KD_RGB(230, 190, 140) : KD_RGB(170, 150, 130)); }
    for (int i = 0; i < MAX_SHOTS; i++) { Shot *s = &g->shot[i]; if (s->life > 0) kd->fill_rect((int16_t)s->x - 1, (int16_t)s->y - 1, 2, 2, KD_WHITE); }
    if (g->inv == 0 || (g->inv / 4) % 2 == 0) {              /* после появления — мигает */
        Ship_Shape(g->sx, g->sy);
        Poly(g->sx, g->sy, 4, g->inv ? KD_GREY : KD_CYAN);
        g->sdrawn = 1;
        if (g->thrust) Flame(KD_RGB(255, 150, 40));
    }
    Hud();
    return 1;
}

int app_main(void)
{
    g = (Game *)kd->malloc(sizeof(Game));
    if (!g) return -1;
    for (;;) {
        memset(g, 0, sizeof(*g));
        g->w = kd->width(); g->h = kd->height();
        g->best = Best_Load(); g->lives = 3; g->hud_dirty = 1;
        Ship_Reset();
        kd->fill(KD_BLACK);
        Center(40, "АСТЕРОИДЫ", KD_YELLOW, KD_FONT_LARGE);
        Center(76, "ВЛЕВО/ВПРАВО - ПОВОРОТ   ВВЕРХ - ТЯГА", KD_GREY, KD_FONT_SMALL);
        Center(88, "ВВОД - ОГОНЬ   ВНИЗ - ПРЫЖОК   НАЗАД - ВЫХОД", KD_GREY, KD_FONT_SMALL);
        Center(110, "ВВОД - НАЧАТЬ", KD_WHITE, KD_FONT_MEDIUM);
        kd->btn_flush();
        for (;;) {
            if (kd->btn_pressed(KD_BTN_BACK)) return 0;
            if (kd->btn_pressed(KD_BTN_OK)) break;
            kd->delay(10);
        }
        kd->fill(KD_BLACK);
        kd->sound(KD_SND_START);
        Wave_Start();
        uint32_t next = kd->millis();
        int alive = 1;
        while (alive) {
            if (kd->btn_pressed(KD_BTN_BACK)) return 0;
            alive = Frame();
            next += FRAME_MS;
            int32_t wait = (int32_t)(next - kd->millis());
            if (wait > 0) kd->delay((uint32_t)wait); else next = kd->millis();
        }
        if (g->score > g->best) { g->best = g->score; Best_Save(g->best); }
        kd->sound(KD_SND_SAD);
        Center(50, "КОРАБЛЬ РАЗБИТ", KD_RED, KD_FONT_MEDIUM);
        char s[48];
        kd->snprintf(s, sizeof(s), "ОЧКИ %lu   РЕКОРД %lu", (unsigned long)g->score, (unsigned long)g->best);
        Center(74, s, KD_WHITE, KD_FONT_SMALL);
        kd->delay(1200);
        kd->btn_flush();
        Center(92, "ВВОД - ЕЩЁ РАЗ", KD_GREY, KD_FONT_SMALL);
        for (;;) {
            if (kd->btn_pressed(KD_BTN_BACK)) return 0;
            if (kd->btn_pressed(KD_BTN_OK)) break;
            kd->delay(10);
        }
    }
}
