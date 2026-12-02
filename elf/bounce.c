/*
 * bounce.c
 *
 * ТАМАГОЧИ: пример приложения .elf — мини-игра «Отскок».
 * ВЛЕВО/ВПРАВО — ракетка, ВВОД — пауза, НАЗАД — выход. Рекорд хранится
 * в /SCRIPTS/bounce.dat. Показывает: float, таблицу указателей на функции
 * (релокации), kd->malloc, файлы, звук, kd->millis для постоянного FPS.
 *
 *  Created on: Nov 7, 2026
 *      Author: MIF
 */
#include "kd.h"

KD_APP("ОТСКОК");

#define PADDLE_W    56
#define PADDLE_H    6
#define BALL_R      5
#define FRAME_MS    20U
#define REC_PATH    "/SCRIPTS/bounce.dat"

typedef struct {
    float x, y, vx, vy;
    int16_t px;                         /* левый край ракетки */
    int16_t w, h;
    uint32_t score, best;
    uint8_t paused;
} Game;

typedef void (*StateFn)(Game *g);

static void St_Play(Game *g);
static void St_Over(Game *g);
static StateFn state = St_Play;         /* указатель на функцию в .data — R_ARM_RELATIVE */

static uint32_t Load_Best(void)
{
    uint32_t v = 0;
    int fd = kd->fopen(REC_PATH, KD_FILE_READ);
    if (fd >= 0) {
        if (kd->fread(fd, &v, sizeof(v)) != (int32_t)sizeof(v)) v = 0;
        kd->fclose(fd);
    }
    return v;
}

static void Save_Best(uint32_t v)
{
    int fd = kd->fopen(REC_PATH, KD_FILE_WRITE);
    if (fd >= 0) {
        kd->fwrite(fd, &v, sizeof(v));
        kd->fclose(fd);
    }
}

static void Reset_Ball(Game *g)
{
    g->x  = (float)(g->w / 2);
    g->y  = 30.0f;
    g->vx = (kd->random() & 1U) ? 2.2f : -2.2f;
    g->vy = 1.6f;
}

static void Draw_Hud(const Game *g)
{
    char s[40];
    kd->fill_rect(0, 0, g->w, 14, KD_BLACK);
    kd->snprintf(s, sizeof(s), "СЧЁТ %lu   РЕКОРД %lu", (unsigned long)g->score, (unsigned long)g->best);
    kd->text(4, 2, s, KD_YELLOW, KD_TRANSPARENT, KD_FONT_SMALL);
}

static void St_Play(Game *g)
{
    int16_t ox = (int16_t)g->x, oy = (int16_t)g->y, opx = g->px;

    if (kd->btn_pressed(KD_BTN_OK)) {
        g->paused ^= 1U;
        if (g->paused) kd->text((int16_t)(g->w / 2 - 30), (int16_t)(g->h / 2), "ПАУЗА", KD_WHITE, KD_BLACK, KD_FONT_MEDIUM);
        else           kd->fill_rect((int16_t)(g->w / 2 - 30), (int16_t)(g->h / 2), 70, 18, KD_BLACK);
    }
    if (g->paused) return;

    if (kd->btn_held(KD_BTN_LEFT)  && g->px > 0)                  g->px = (int16_t)(g->px - 4);
    if (kd->btn_held(KD_BTN_RIGHT) && g->px < g->w - PADDLE_W)    g->px = (int16_t)(g->px + 4);

    g->x += g->vx;
    g->y += g->vy;
    if (g->x < BALL_R)             { g->x = BALL_R;             g->vx = -g->vx; }
    if (g->x > g->w - BALL_R - 1)  { g->x = (float)(g->w - BALL_R - 1); g->vx = -g->vx; }
    if (g->y < 14 + BALL_R)        { g->y = 14 + BALL_R;        g->vy = -g->vy; }

    int16_t pad_y = (int16_t)(g->h - PADDLE_H - 2);
    if (g->vy > 0 && g->y + BALL_R >= pad_y && g->x >= g->px && g->x <= g->px + PADDLE_W) {
        float hit = (g->x - (float)(g->px + PADDLE_W / 2)) / (float)(PADDLE_W / 2);   /* -1..1 */
        g->vy = -(g->vy * 1.04f);
        g->vx = g->vx + hit * 1.2f;
        g->score++;
        kd->tone(1200, 15);
        Draw_Hud(g);
    } else if (g->y > g->h) {
        state = St_Over;
        return;
    }

    kd->fill_circle(ox, oy, BALL_R, KD_BLACK);
    if (opx != g->px) kd->fill_rect(opx, pad_y, PADDLE_W, PADDLE_H, KD_BLACK);
    kd->fill_rect(g->px, pad_y, PADDLE_W, PADDLE_H, KD_CYAN);
    kd->fill_circle((int16_t)g->x, (int16_t)g->y, BALL_R, KD_WHITE);
}

static void St_Over(Game *g)
{
    char s[40];
    kd->sound(KD_SND_SAD);
    if (g->score > g->best) { g->best = g->score; Save_Best(g->best); }
    kd->fill(KD_BLACK);
    kd->text(10, 20, "ИГРА ОКОНЧЕНА", KD_RED, KD_TRANSPARENT, KD_FONT_MEDIUM);
    kd->snprintf(s, sizeof(s), "СЧЁТ %lu  РЕКОРД %lu", (unsigned long)g->score, (unsigned long)g->best);
    kd->text(10, 50, s, KD_WHITE, KD_TRANSPARENT, KD_FONT_SMALL);
    kd->text(10, 70, "ВВОД - ЕЩЁ РАЗ, НАЗАД - ВЫХОД", KD_GREY, KD_TRANSPARENT, KD_FONT_SMALL);
    kd->btn_flush();
    for (;;) {
        if (kd->btn_pressed(KD_BTN_BACK)) kd->exit(0);
        if (kd->btn_pressed(KD_BTN_OK)) break;
        kd->delay(10);
    }
    g->score = 0;
    kd->fill(KD_BLACK);
    Reset_Ball(g);
    Draw_Hud(g);
    state = St_Play;
}

int app_main(void)
{
    Game *g = (Game *)kd->malloc(sizeof(Game));     /* на куче приложения — освободится при выходе */
    if (!g) return -1;
    memset(g, 0, sizeof(*g));
    g->w = kd->width();
    g->h = kd->height();
    g->px = (int16_t)((g->w - PADDLE_W) / 2);
    g->best = Load_Best();

    kd->fill(KD_BLACK);
    Reset_Ball(g);
    Draw_Hud(g);
    kd->sound(KD_SND_START);

    uint32_t next = kd->millis();
    while (!kd->btn_pressed(KD_BTN_BACK)) {
        state(g);
        next += FRAME_MS;
        int32_t wait = (int32_t)(next - kd->millis());
        if (wait > 0) kd->delay((uint32_t)wait);
        else next = kd->millis();                   /* не успели — без догонялок */
    }
    kd->free(g);
    return 0;
}
