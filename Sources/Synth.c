/* HEPTALUX synth: one engine, one hundred tunes and eight AHX modules. Each scene is a row of data with its
   own tempo, meter, key, chords, patterns and timbres. Lock-free towards the UI. */
#include "Synth.h"
#include "Modules.h"
#include <math.h>
#include <stdatomic.h>
#include <string.h>

#define TAU 6.283185307179586
#define ECHO 131072
#define H (-99)   /* hold */
#define R (-98)   /* rest */

enum { MAJ, MIN, SUS, MA7, MI7 };
static const int kChord[5][4] = {{0,4,7,12}, {0,3,7,12}, {0,2,7,12}, {0,4,7,11}, {0,3,7,10}};
enum { B_PULSE, B_FM, B_ACID, B_SUB, B_REESE };
enum { A_NONE, A_CHIP, A_PLUCK, A_BELL, A_STAB };
enum { L_NONE, L_PULSE, L_BELL, L_SOFT, L_SUPER };
enum { KICK, SNARE, HAT, OPEN, PERC, NDRUM };

/* step masks: bit n = sixteenth n of the bar */
#define S1(a) (1u<<(a))
#define S2(a,b) (S1(a)|S1(b))
#define S4(a,b,c,d) (S2(a,b)|S2(c,d))
#define EIGHTHS 0x55555555u
#define ALL16 0xFFFFFFFFu

typedef struct {
    double bpm; int beats, bars, key, chordBars;
    int prog[4][2];
    uint32_t drum[NDRUM]; float drumLv[NDRUM]; float kickHz, kickDecay;
    int bass; int bassPat[32]; float cut, cutEnv, res, bassLv;
    int arp; int arpOct; uint32_t arpMask; float arpLv;
    int lead; int leadLen; int leadPat[64]; float leadLv;
    float pad, padCut, echoBeats, echoFb, wet, verb;
    int enter[8];   /* first bar for: kick snare hat open perc bass arp lead */
} Tune;

#ifndef HX_TUNE_CONST
#define HX_TUNE_CONST const      /* the exporter solos parts by changing its own copy */
#endif
static HX_TUNE_CONST Tune T[HX_SCENES] = {
/* 1 RASTER HORIZON: 110, C minor, half-time space synth */
[0] = {110,4,16,3,1, {{0,MIN},{-4,MAJ},{3,MAJ},{-2,MAJ}},
 {S2(0,10),S1(8),EIGHTHS,S1(14),0}, {.95f,.9f,.6f,.5f,0}, 44,7.0f,
 B_PULSE,{0,R,0,0, R,0,12,R, 0,R,0,R, 7,0,12,10}, 160,1500,.34f,.46f,
 A_CHIP,24,ALL16,.075f,
 L_PULSE,32,{7,H,H,H,12,H,14,H, 15,H,H,14,H,H,12,H, 10,H,H,H,15,H,19,H, 17,H,H,H,14,H,10,H}, .15f,
 .17f,.05f,.75f,.55f,1.0f,.35f, {0,2,2,4,0,0,2,4}},
/* 2 FERRO HEART: 128, E phrygian, industrial body music */
[1] = {128,4,16,-5,1, {{0,MIN},{0,MIN},{1,MAJ},{0,MIN}},
 {S4(0,4,8,12),S2(4,12),ALL16,S4(2,6,10,14),S4(3,6,11,15)}, {1,.8f,.35f,.7f,.8f}, 48,9.0f,
 B_FM,{0,R,0,0, 12,0,R,0, 0,R,0,12, 0,0,10,12}, 900,2400,.5f,.42f,
 A_NONE,24,0,0,
 L_SUPER,32,{12,R,12,R,13,H,12,R, R,R,12,R,10,R,8,R, 13,R,13,R,17,H,13,R, 12,H,H,H,10,H,8,H}, .12f,
 .07f,.10f,.75f,.35f,.6f,.22f, {0,2,1,2,4,0,0,6}},
/* 3 HOPF LOOM: 92, D lydian, floating bells */
[2] = {92,4,12,5,1, {{0,MA7},{2,MAJ},{-3,MI7},{-5,SUS}},
 {S1(0),0,S2(6,14),0,0}, {.55f,0,.4f,0,0}, 42,5.0f,
 B_SUB,{0,H,H,H, H,H,H,H, H,H,H,H, 7,H,H,H}, 300,0,.6f,.40f,
 A_BELL,36,EIGHTHS,.13f,
 L_BELL,32,{16,H,14,H,11,H,7,H, 18,H,H,16,14,H,H,H, 14,H,16,H,11,H,H,H, 9,H,14,H,16,H,H,H}, .16f,
 .24f,.045f,.75f,.62f,1.2f,.75f, {4,0,2,0,0,0,0,4}},
/* 4 MYCELIUM: 120, G minor, squelching acid */
[3] = {120,4,16,-2,2, {{0,MIN},{0,MIN},{3,MAJ},{-2,MAJ}},
 {S4(0,4,8,12),S2(4,12),ALL16,S4(2,6,10,14),S2(7,13)}, {1,.7f,.35f,.8f,.5f}, 47,8.0f,
 B_ACID,{0,0,12,0, 3,R,0,10, 0,12,R,0, 7,0,3,-2}, 170,2600,.10f,.42f,
 A_STAB,24,S2(3,10),.09f,
 L_NONE,1,{R},0,
 .08f,.06f,.75f,.5f,.8f,.25f, {0,4,2,2,6,0,4,0}},
/* 5 PRISM ENGINE: 132, F sharp minor, crystalline trance */
[4] = {132,4,16,-3,1, {{-4,MAJ},{3,MAJ},{-2,MAJ},{0,MIN}},
 {S4(0,4,8,12),S2(4,12),ALL16,S4(2,6,10,14),0}, {1,.7f,.3f,.8f,0}, 50,9.0f,
 B_PULSE,{R,R,0,0, R,R,0,0, R,R,0,0, R,R,0,12}, 260,1700,.40f,.48f,
 A_PLUCK,36,ALL16,.12f,
 L_SUPER,32,{12,H,15,H,H,12,H,15, 19,H,H,H,15,H,19,H, 17,H,14,H,H,17,H,14, 15,H,12,H,H,H,14,H}, .15f,
 .13f,.09f,.75f,.55f,.9f,.45f, {2,4,2,4,0,2,0,8}},
/* 6 CURVED CITY: 140 in 7/4 for the {7,3} tiling, A minor chip rush (4+4+3+3) */
[5] = {140,7,12,0,1, {{0,MIN},{5,MIN},{-4,MAJ},{-2,MAJ}},
 {S4(0,8,16,22),S4(4,12,20,26),EIGHTHS,S4(6,14,19,25),0}, {1,.75f,.5f,.5f,0}, 50,10.0f,
 B_PULSE,{0,R,0,12, 0,R,0,0, 0,R,0,12, 0,R,7,0, 0,R,0,12, 0,R, 0,0,12, 0,R,7}, 240,2200,.36f,.46f,
 A_CHIP,24,EIGHTHS,.10f,
 L_PULSE,56,{12,H,15,H,19,H,15,H,12,H,14,15,H,14, 17,H,20,H,17,H,12,H,17,H,H,15,H,14,
             12,H,15,H,20,H,19,H,15,H,H,12,H,14, 14,H,17,H,19,H,17,H,14,H,H,10,H,11}, .16f,
 .10f,.07f,.5f,.4f,.8f,.25f, {0,1,1,2,0,0,0,4}},
/* 7 GLASS REEF: 84, B flat minor, deep dub */
[6] = {84,4,12,1,2, {{0,MI7},{5,MI7},{-4,MA7},{0,MI7}},
 {S2(0,8),S1(8),S4(2,6,10,14),S1(14),S2(5,11)}, {.95f,.6f,.5f,.4f,.35f}, 40,5.5f,
 B_SUB,{0,H,R,0, H,R,3,H, 5,H,R,3, H,0,R,R}, 260,0,.6f,.58f,
 A_STAB,24,S2(2,10),.17f,
 L_SOFT,32,{12,H,10,H,7,H,H,H, R,R,R,R,3,5,7,H, 10,H,H,7,5,H,H,H, R,R,R,R,R,R,R,R}, .17f,
 .09f,.045f,.75f,.72f,1.5f,.55f, {1,2,1,4,3,0,0,4}},
/* 8 SINGING SAND: 104, D dorian, marimba; every chord is a new plate figure */
[7] = {104,4,12,5,1, {{0,MIN},{5,MAJ},{3,MAJ},{-2,MAJ}},
 {S4(0,6,8,14),S1(4)|S1(12),ALL16,0,S4(3,7,10,15)}, {.8f,.35f,.5f,0,.45f}, 46,8.0f,
 B_SUB,{0,H,R,0, R,R,7,H, 0,H,R,R, 12,H,7,H}, 320,0,.6f,.48f,
 A_BELL,24,S4(0,3,6,10)|S2(12,14),.20f,
 L_BELL,32,{12,H,H,15,H,14,12,H, 17,H,H,H,12,H,H,H, 15,H,H,19,H,17,15,H, 14,H,H,H,10,H,H,H}, .13f,
 .10f,.05f,.75f,.5f,.8f,.5f, {0,4,2,0,2,0,0,4}},
/* 9 INK STORM: 174, F minor, liquid drum and bass */
[8] = {174,4,24,-4,2, {{0,MIN},{-4,MAJ},{3,MAJ},{-5,MIN}},
 {S2(0,10),S2(4,12),EIGHTHS,S1(14),S4(7,9,15,3)}, {1,1,.6f,.5f,.3f}, 52,11.0f,
 B_REESE,{0,H,H,H, H,H,0,H, H,H,0,H, H,H,12,H}, 220,700,.45f,.42f,
 A_PLUCK,36,S4(0,3,6,11),.08f,
 L_SOFT,64,{12,H,H,H,H,H,H,H, 15,H,H,H,14,H,H,H, 12,H,H,H,H,H,8,H, 15,H,H,H,H,H,H,H,
            19,H,H,H,H,H,17,H, 15,H,H,H,H,H,H,H, 14,H,H,H,10,H,H,H, 7,H,H,H,H,H,H,H}, .15f,
 .18f,.055f,.75f,.5f,.9f,.5f, {4,4,2,4,8,2,0,8}},
/* 10 120-CELL: 120 in 5/4 for five-fold symmetry, B minor clockwork */
[9] = {120,5,12,2,1, {{0,MIN},{3,MAJ},{-2,MAJ},{5,MIN}},
 {S2(0,12),S2(8,16),EIGHTHS,S1(18),S4(3,6,11,15)}, {.95f,.7f,.4f,.4f,.35f}, 47,8.0f,
 B_FM,{0,R,R,0, R,R,0,R, 12,R,R,R, 0,R,R,0, 7,R,12,R}, 600,900,.5f,.36f,
 A_BELL,36,EIGHTHS,.15f,
 L_SUPER,40,{12,H,H,14,H,H,15,H,19,H, 15,H,H,H,H,H,10,H,14,H, 14,H,H,17,H,H,14,H,10,H, 17,H,H,H,H,H,12,H,14,H}, .12f,
 .16f,.06f,.625f,.5f,.9f,.55f, {0,2,1,4,4,0,0,4}},
/* 11 NORDLYS: 76, E minor, frozen pads and a lone whistle */
[10] = {76,4,8,7,1, {{0,MIN},{-4,MA7},{3,MAJ},{-2,SUS}},
 {S1(0),0,0,0,0}, {.45f,0,0,0,0}, 38,3.5f,
 B_SUB,{0,H,H,H, H,H,H,H, H,H,H,H, H,H,H,H}, 200,0,.6f,.34f,
 A_BELL,24,S4(4,7,10,14),.10f,
 L_SOFT,32,{R,R,7,H,10,H,12,H, 15,H,H,H,12,H,H,H, 14,H,H,10,7,H,H,H, 10,H,H,H,5,H,H,H}, .20f,
 .30f,.04f,.75f,.6f,1.3f,.95f, {2,0,0,0,0,0,1,2}},
/* 12 BEAT TUNNEL: 140, A minor, everything at once */
[11] = {140,4,20,0,1, {{-4,MAJ},{-2,MAJ},{0,MIN},{3,MAJ}},
 {S4(0,4,8,12),S2(4,12),ALL16,S4(2,6,10,14),S2(7,15)}, {1,.85f,.35f,.9f,.4f}, 50,9.0f,
 B_PULSE,{R,0,0,0, R,0,0,12, R,0,0,0, R,0,12,0}, 260,2600,.30f,.46f,
 A_CHIP,24,ALL16,.075f,
 L_SUPER,32,{15,H,H,12,H,H,15,H, 17,H,H,14,H,H,17,19, 19,H,H,H,15,H,12,H, 15,H,H,19,H,H,22,H}, .17f,
 .12f,.09f,.75f,.5f,.9f,.35f, {0,2,1,2,8,0,2,4}},
/* 13 BIOLUME: 98, E flat, underwater deep house */
[12] = {98,4,12,6,1, {{0,MA7},{-3,MI7},{-7,MA7},{-5,SUS}},
 {S4(0,4,8,12),S2(4,12),EIGHTHS,S4(2,6,10,14),S4(3,7,11,14)}, {.8f,.35f,.3f,.55f,.3f}, 44,7.0f,
 B_SUB,{0,H,R,R, R,R,0,H, R,R,7,H, R,R,12,H}, 300,0,.6f,.46f,
 A_STAB,24,S4(2,5,10,13),.10f,
 L_BELL,32,{11,H,H,7,H,H,12,H, 14,H,H,H,12,H,H,H, 11,H,H,7,H,H,4,H, 9,H,H,H,H,H,H,H}, .13f,
 .20f,.05f,.75f,.6f,1.1f,.6f, {0,2,1,2,4,0,1,4}},
/* 14 STRANGE WEATHER: 138 in 3/4, G sharp minor, a restless waltz */
[13] = {138,3,24,-1,2, {{0,MIN},{-4,MAJ},{3,MAJ},{-2,MAJ}},
 {S1(0),S2(4,8),S4(2,6,10,11),0,S2(3,9)}, {.85f,.3f,.45f,0,.3f}, 45,7.0f,
 B_REESE,{0,H,H,H, H,H,H,H, 7,H,12,H}, 200,600,.45f,.34f,
 A_PLUCK,36,EIGHTHS,.12f,
 L_SOFT,48,{12,H,H,H,15,H, 14,H,H,H,10,H, 12,H,H,H,H,H, 8,H,H,H,H,H,
            10,H,H,H,15,H, 19,H,H,H,17,H, 17,H,H,H,14,H, 10,H,H,H,11,H}, .17f,
 .20f,.055f,1.0f,.55f,1.0f,.7f, {4,8,4,0,8,2,0,4}},
/* 15 SOLAR FORGE: 90, F sharp phrygian, slow and very heavy */
[14] = {90,4,12,-3,1, {{0,MIN},{1,MAJ},{-2,MIN},{0,MIN}},
 {S4(0,3,10,11),S1(8),EIGHTHS,S1(14),S4(6,7,13,15)}, {1,1,.4f,.6f,.6f}, 41,5.5f,
 B_ACID,{0,H,0,R, 0,R,12,H, 0,H,0,R, 13,H,12,10}, 140,1500,.22f,.52f,
 A_NONE,24,0,0,
 L_SUPER,32,{12,H,H,H,13,H,12,H, 17,H,H,H,13,H,H,H, 10,H,H,H,13,H,10,H, 12,H,H,H,H,H,H,H}, .13f,
 .16f,.05f,.75f,.5f,.8f,.55f, {0,2,2,4,4,0,0,4}},
/* 16 FIVEFOLD SEA: 100 in 5/4, D, gongs and slow gold */
[15] = {100,5,10,5,1, {{0,SUS},{3,MA7},{-2,SUS},{5,MI7}},
 {S2(0,12),S1(16),S4(4,10,14,18),0,S4(6,9,13,19)}, {.85f,.3f,.45f,0,.5f}, 44,6.5f,
 B_SUB,{0,H,H,R, 0,H,R,R, 7,H,H,R, 12,H,R,0, H,R,7,H}, 300,0,.6f,.44f,
 A_BELL,24,EIGHTHS|S2(5,13),.15f,
 L_BELL,40,{12,H,H,H,14,H,19,H,H,H, 15,H,H,H,H,H,10,H,14,H, 17,H,H,H,14,H,10,H,H,H, 12,H,H,H,H,H,17,H,19,H}, .14f,
 .20f,.05f,.625f,.55f,1.0f,.7f, {0,4,1,0,2,0,0,2}},
/* 17 POLES AND ZEROS: 126, C sharp minor, dry electro */
[16] = {126,4,16,4,2, {{0,MIN},{-4,MAJ},{5,MIN},{-2,MAJ}},
 {S4(0,6,10,11),S2(4,12),ALL16,S1(14),S4(2,7,9,15)}, {1,.9f,.4f,.6f,.45f}, 48,9.0f,
 B_FM,{0,R,12,0, R,0,R,10, 0,R,0,12, R,7,R,3}, 700,2600,.45f,.46f,
 A_CHIP,24,S4(0,3,6,8)|S2(11,14),.10f,
 L_PULSE,32,{12,R,R,15,R,R,19,R, 17,H,15,H,12,R,10,R, 12,R,R,15,R,R,20,R, 19,H,17,H,14,H,H,H}, .13f,
 .10f,.07f,.75f,.55f,.9f,.3f, {0,2,1,2,4,0,2,6}},
/* 18 TURING SKIN: 112, G minor, organic breakbeat */
[17] = {112,4,14,-2,1, {{0,MI7},{5,MI7},{3,MA7},{-2,MAJ}},
 {S4(0,7,10,3),S4(4,12,9,15),EIGHTHS,S2(6,14),S4(1,5,11,13)}, {.95f,.7f,.5f,.4f,.3f}, 46,8.0f,
 B_ACID,{0,H,R,0, R,3,R,H, 5,H,R,0, R,10,12,R}, 150,1100,.16f,.44f,
 A_PLUCK,24,S4(0,3,8,11)|S2(6,14),.13f,
 L_SOFT,32,{12,H,H,15,H,H,17,H, 19,H,H,H,17,H,15,H, 14,H,H,15,H,H,10,H, 12,H,H,H,H,H,H,H}, .15f,
 .15f,.05f,.75f,.5f,1.0f,.5f, {0,2,1,2,2,0,1,4}},
/* 19 LASER HALL: 140, E minor, hands in the air */
[18] = {140,4,18,-5,2, {{0,MIN},{-4,MAJ},{3,MAJ},{-2,MAJ}},
 {S4(0,4,8,12),S2(4,12),ALL16,S4(2,6,10,14),S1(15)}, {1,.95f,.3f,1,.4f}, 52,9.5f,
 B_REESE,{R,R,0,0, R,R,0,0, R,R,0,0, R,R,0,12}, 300,1600,.35f,.46f,
 A_PLUCK,36,ALL16,.12f,
 L_SUPER,64,{12,R,12,R,12,R,15,H, 14,H,H,H,10,H,H,H, 12,R,12,R,12,R,19,H, 17,H,H,H,15,H,14,H,
             15,R,15,R,15,R,19,H, 22,H,H,H,19,H,H,H, 14,R,14,R,14,R,17,H, 22,H,19,H,17,H,14,H}, .16f,
 .12f,.09f,.75f,.5f,1.0f,.45f, {0,2,1,2,4,0,2,4}},
/* 20 INFINITE CLOCK: 120, A minor, ticking music box */
[19] = {120,4,15,0,1, {{0,MIN},{5,MIN},{-5,MAJ},{0,MIN}},
 {S2(0,8),S1(12),S4(0,4,8,12)|S4(2,6,10,14),0,S4(0,4,8,12)}, {.85f,.4f,.7f,0,.55f}, 46,8.0f,
 B_PULSE,{0,R,R,R, 7,R,R,R, 12,R,R,R, 7,R,3,R}, 240,700,.4f,.36f,
 A_BELL,36,EIGHTHS,.15f,
 L_BELL,32,{12,H,14,H,15,H,19,H, 20,H,19,H,17,H,H,H, 19,H,17,H,14,H,11,H, 12,H,H,H,R,R,7,11}, .15f,
 .13f,.05f,.5f,.45f,.8f,.5f, {2,6,0,0,0,1,0,2}},
/* 21 OTHER SIDE: 72, F minor, the long fall */
[20] = {72,4,10,-4,2, {{0,MIN},{-4,MA7},{3,MAJ},{5,MI7}},
 {S2(0,3),0,0,0,S1(12)}, {.7f,0,0,0,.2f}, 36,3.2f,
 B_REESE,{0,H,H,H, H,H,H,H, H,H,H,H, H,H,H,H}, 120,260,.4f,.36f,
 A_PLUCK,24,S4(0,3,6,11),.09f,
 L_SOFT,64,{12,H,H,H,H,H,15,H, 19,H,H,H,H,H,H,H, 20,H,H,H,19,H,15,H, 12,H,H,H,H,H,H,H,
            15,H,H,H,H,H,17,H, 22,H,H,H,19,H,H,H, 17,H,H,H,H,H,12,H, 15,H,H,H,H,H,H,H}, .19f,
 .32f,.045f,.75f,.65f,1.4f,1.0f, {1,0,0,0,2,0,3,2}},
/* 22 SOAP OPERA: 108 in 3/4, B flat, weightless waltz */
[21] = {108,3,18,1,1, {{0,MA7},{-3,MI7},{5,MA7},{-5,SUS}},
 {S1(0),S2(4,8),S4(2,6,10,11),0,0}, {.5f,.16f,.4f,0,0}, 44,6.0f,
 B_SUB,{0,H,H,H, H,R,R,R, 7,H,R,R}, 300,0,.6f,.36f,
 A_BELL,36,S4(2,4,8,10),.12f,
 L_SOFT,48,{11,H,H,H,7,H, 12,H,H,H,16,H, 14,H,H,H,12,H, 9,H,H,H,H,H,
            11,H,H,H,14,H, 19,H,H,H,16,H, 17,H,H,H,12,H, 14,H,H,H,9,H}, .16f,
 .20f,.05f,1.0f,.5f,1.1f,.75f, {1,2,1,0,0,0,0,2}},
/* 23 MIDNIGHT: 128, D major, ten seconds to the new year, for half a minute */
[22] = {128,4,16,5,1, {{0,MAJ},{-5,MAJ},{-3,MIN},{5,MAJ}},
 {S4(0,4,8,12),S2(4,12),ALL16,S4(2,6,10,14),0}, {1,.85f,.35f,.8f,0}, 50,8.5f,
 B_PULSE,{0,R,0,0, R,0,0,R, 0,R,0,0, 12,R,7,R}, 260,1800,.38f,.44f,
 A_PLUCK,24,ALL16,.10f,
 L_SUPER,32,{16,H,H,14,H,H,12,H, 11,H,H,14,H,H,19,H, 16,H,H,14,H,H,12,H, 9,H,12,H,17,H,16,14}, .16f,
 .16f,.08f,.75f,.5f,1.0f,.55f, {0,2,1,2,0,0,1,2}},
/* 24 KNOTTED LIGHT: 116 in 6/4, E flat minor, two voices that never let go of each other */
[23] = {116,6,10,6,2, {{0,MIN},{-4,MA7},{3,MAJ},{5,MI7}},
 {S4(0,6,12,18),S2(9,21),EIGHTHS,0,S4(3,8,15,20)}, {.85f,.4f,.35f,0,.35f}, 45,7.5f,
 B_REESE,{0,H,H,7, H,H,0,H, H,12,H,H, 0,H,H,7, H,H,3,H, H,5,H,H}, 200,650,.45f,.36f,
 A_PLUCK,24,0x492492u,.13f,
 L_BELL,48,{12,H,H,15,H,H,19,H,H,15,H,H, 20,H,H,19,H,H,15,H,H,12,H,H, 15,H,H,19,H,H,22,H,H,19,H,H, 17,H,H,20,H,H,24,H,H,19,H,H}, .14f,
 .18f,.055f,.75f,.55f,1.0f,.65f, {0,3,1,0,2,0,0,2}},
/* 25 QUANTUM SCROLLER: 118, D minor, granular glitch and uncertain claps */
[24] = {118,4,16,5,2, {{0,MI7},{-2,MAJ},{3,MA7},{-5,MIN}},
 {S4(0,3,8,11),S2(4,13),ALL16,S2(6,14),S4(2,5,9,15)}, {1,.8f,.35f,.45f,.4f}, 48,9.0f,
 B_ACID,{0,H,R,0, R,R,12,R, 0,H,R,7, R,3,R,0}, 200,1700,.18f,.42f,
 A_CHIP,36,S4(0,3,5,8)|S4(10,11,13,14),.09f,
 L_SOFT,64,{12,H,H,H,17,H,H,H, 15,H,H,H,H,H,14,H, 12,H,H,H,10,H,H,H, 14,H,H,H,H,H,H,H,
            15,H,H,H,19,H,H,H, 22,H,H,H,H,H,19,H, 14,H,H,H,17,H,H,H, 11,H,H,H,H,H,H,H}, .16f,
 .14f,.05f,.75f,.6f,1.1f,.5f, {0,2,1,2,2,1,0,4}},
/* 26 MAGIC WINDOW: 92, A flat, one word a bar */
[25] = {92,4,16,-1,1, {{0,MA7},{5,MA7},{-3,MI7},{-5,SUS}},
 {S1(0),S1(8),S4(2,6,10,14),0,S1(12)}, {.8f,.25f,.3f,0,.25f}, 42,5.0f,
 B_SUB,{0,H,H,H, H,H,R,0, H,H,7,H, H,H,R,R}, 260,0,.6f,.42f,
 A_BELL,24,S4(0,2,4,6),.17f,
 L_SOFT,32,{16,H,H,H,H,H,14,H, 12,H,H,H,16,H,H,H, 19,H,H,H,16,H,12,H, 14,H,H,H,H,H,H,H}, .17f,
 .24f,.045f,.75f,.55f,1.1f,.8f, {0,4,2,0,4,0,0,2}},
/* 27 LIVING LIQUID: 136, F sharp minor, restless broken techno */
[26] = {136,4,18,-3,2, {{0,MIN},{0,MIN},{-4,MAJ},{1,MAJ}},
 {S4(0,6,10,13),S2(4,12),ALL16,S2(2,10),S4(3,7,11,14)}, {1,.8f,.35f,.6f,.45f}, 49,9.0f,
 B_FM,{0,0,R,12, R,0,0,R, 0,R,1,0, R,0,12,R}, 500,2600,.42f,.46f,
 A_STAB,24,S2(5,11),.11f,
 L_PULSE,32,{12,R,R,13,R,R,12,R, 8,H,H,R,R,R,10,R, 12,R,R,17,R,R,13,R, 12,H,H,H,R,R,R,R}, .11f,
 .09f,.06f,.75f,.55f,.9f,.35f, {0,2,1,2,4,0,2,6}},
/* 28 TIME MIRROR: 100, D dorian, every phrase is a palindrome: bar two is bar one backwards */
[27] = {100,4,16,5,1, {{0,MI7},{5,MAJ},{5,MAJ},{0,MI7}},
 {S2(0,15),S2(4,11),S4(2,6,9,13),S2(7,8),S4(3,5,10,12)}, {.9f,.45f,.35f,.35f,.3f}, 46,6.0f,
 B_SUB,{0,H,H,7, H,H,12,R, R,12,H,H, 7,H,H,0}, 280,300,.5f,.44f,
 A_BELL,24,S4(0,3,6,7)|S4(8,9,12,15),.11f,
 L_BELL,32,{12,H,14,H,15,H,19,H, 22,H,19,H,24,H,H,H, H,H,H,24,H,19,H,22, H,19,H,15,H,14,H,12}, .16f,
 .24f,.05f,.75f,.55f,1.1f,.8f, {0,1,2,3,3,2,1,0}},
/* 29 TWO TRUTHS: 110, E minor against G major: the same notes, two readings */
[28] = {110,4,16,-5,2, {{0,MI7},{-5,MA7},{0,MI7},{3,MAJ}},
 {S4(0,7,8,14),S2(4,12),EIGHTHS,S2(6,14),S4(3,6,11,14)}, {1,.7f,.4f,.45f,.35f}, 47,8.0f,
 B_FM,{0,R,H,0, R,R,7,R, 3,R,H,3, R,R,10,R}, 400,1500,.4f,.42f,
 A_PLUCK,24,ALL16,.075f,
 L_BELL,64,{12,H,H,H,15,H,H,H, 19,H,H,H,15,H,H,H, 14,H,H,H,17,H,H,H, 22,H,H,H,H,H,H,H,
            24,H,H,H,19,H,H,H, 15,H,H,H,19,H,H,H, 15,H,H,H,12,H,H,H, 10,H,H,H,H,H,H,H}, .15f,
 .17f,.05f,.75f,.55f,1.0f,.6f, {0,2,1,3,4,2,0,2}},
/* 30 CHIMERA: 132, B minor, half the kit locked to the grid, half beside it */
[29] = {132,4,18,2,1, {{0,MIN},{0,MIN},{-4,MAJ},{-2,MAJ}},
 {S4(0,4,8,12),S2(4,12),ALL16,S4(2,6,10,14),S4(3,5,11,13)}, {1,.75f,.3f,.55f,.45f}, 49,9.0f,
 B_ACID,{0,R,0,12, R,0,R,3, 0,R,0,10, R,0,7,R}, 220,1900,.2f,.44f,
 A_STAB,24,S2(3,11)|S2(6,14),.10f,
 L_SOFT,64,{12,H,H,H,H,H,H,H, 15,H,H,H,H,H,14,H, 12,H,H,H,H,H,H,H, 7,H,H,H,H,H,H,H,
           19,H,H,H,H,H,H,H, 17,H,H,H,H,H,15,H, 14,H,H,H,H,H,H,H, 10,H,H,H,H,H,14,H}, .11f,
 .12f,.06f,.75f,.55f,1.0f,.45f, {0,2,1,2,4,0,2,6}},
/* 31 MELTING POINT: 84, C minor, ice cracks on the off-beats */
[30] = {84,4,12,3,1, {{0,MI7},{-4,MA7},{3,MAJ},{-2,SUS}},
 {S2(0,10),S1(8),S4(2,6,10,14),S1(14),S4(3,7,9,13)}, {.95f,.6f,.35f,.4f,.45f}, 43,5.0f,
 B_SUB,{0,H,H,H, H,H,0,R, H,H,7,H, H,12,R,R}, 300,200,.6f,.46f,
 A_BELL,36,S4(1,3,6,9)|S2(11,14),.12f,
 L_BELL,32,{19,H,H,H,15,H,H,H, 14,H,H,12,H,H,H,H, 24,H,H,H,22,H,H,H, 19,H,H,H,H,H,17,H}, .16f,
 .22f,.045f,.75f,.55f,1.1f,.8f, {0,3,1,4,0,2,4,2}},
/* 32 CONCRETE: 134, G minor, big filtered 64k techno */
[31] = {134,4,18,-2,2, {{0,MIN},{0,MIN},{-4,MAJ},{3,MAJ}},
 {S4(0,4,8,12),S2(4,12),ALL16,S4(2,6,10,14),S2(7,15)}, {1,.8f,.35f,.6f,.35f}, 50,9.0f,
 B_REESE,{0,H,0,R, 0,H,R,0, 0,H,3,R, 0,R,10,7}, 200,1600,.22f,.46f,
 A_STAB,24,S4(0,3,6,11),.12f,
 L_SUPER,64,{12,H,H,H,H,H,15,H, 14,H,H,H,10,H,H,H, 12,H,H,H,H,H,H,H, H,H,H,H,H,H,H,H,
             20,H,H,H,H,H,19,H, 15,H,H,H,12,H,H,H, 14,H,H,H,H,H,H,H, 17,H,H,H,15,H,14,H}, .085f,
 .10f,.07f,.75f,.55f,.9f,.4f, {0,2,1,2,4,0,2,6}},
/* 33 OPERATORS: 128, F minor, one more layer for every operator */
[32] = {128,4,16,-4,1, {{0,MI7},{-4,MA7},{-2,MAJ},{3,MAJ}},
 {S4(0,4,8,12),S2(4,12),EIGHTHS,S4(2,6,10,14),S4(3,7,10,15)}, {1,.7f,.45f,.5f,.35f}, 49,8.0f,
 B_PULSE,{0,R,0,12, R,0,R,0, 0,R,12,0, R,7,R,10}, 300,1500,.35f,.42f,
 A_CHIP,24,ALL16,.085f,
 L_PULSE,32,{12,H,H,15,H,H,19,H, 17,H,H,15,H,H,14,H, 12,H,H,19,H,H,22,H, 19,H,H,H,17,H,15,H}, .12f,
 .11f,.06f,.75f,.5f,1.0f,.4f, {0,3,1,4,5,1,2,6}},
/* 34 SOLAR STORM: 126, C sharp minor, a slow giant over a fast floor */
[33] = {126,4,20,4,2, {{0,MIN},{-4,MA7},{3,MAJ},{-2,SUS}},
 {S4(0,4,8,12),S2(4,12),EIGHTHS,S4(2,6,10,14),S4(3,6,11,14)}, {1,.75f,.45f,.6f,.35f}, 46,7.5f,
 B_REESE,{0,H,H,R, 0,H,R,12, 0,H,H,R, 7,H,10,R}, 170,1100,.30f,.46f,
 A_PLUCK,24,ALL16,.085f,
 L_SOFT,64,{12,H,H,H,H,H,H,H, 15,H,H,H,19,H,H,H, 20,H,H,H,H,H,19,H, 15,H,H,H,12,H,H,H,
            14,H,H,H,H,H,H,H, 19,H,H,H,22,H,H,H, 24,H,H,H,H,H,22,H, 19,H,H,H,17,H,14,H}, .16f,
 .17f,.055f,.75f,.6f,1.1f,.6f, {0,4,2,2,4,0,2,4}},
/* 35 GARDEN OF HOURS: 104 in 3/4, F major, a music box; twelve beats a year, one chord a season */
[34] = {104,3,24,-4,1, {{0,MA7},{5,MA7},{-3,MI7},{-5,SUS}},
 {S1(0),S1(8),S2(4,8),S1(10),S4(2,5,7,11)}, {.75f,.30f,.45f,.3f,.30f}, 43,6.0f,
 B_SUB,{0,H,H,R, 7,H,R,R, 12,H,7,R}, 300,0,.6f,.42f,
 A_BELL,36,EIGHTHS,.13f,
 L_BELL,48,{16,H,H,H,14,H,11,H,H,H,7,H, 12,H,H,H,H,H,16,H,H,H,19,H,
            15,H,H,H,12,H,10,H,H,H,7,H, 14,H,H,H,H,H,H,H,12,H,11,H}, .17f,
 .22f,.045f,.75f,.62f,1.2f,.75f, {4,8,4,8,8,1,0,2}},
/* 36 DO NOT LOOK: 112, E minor, a held breath, a blink on every eighth beat */
[35] = {112,4,20,-5,1, {{0,MIN},{1,MA7},{0,MIN},{-4,MA7}},
 {S2(0,10),S1(12),S4(2,6,10,14),S1(14),S2(3,11)}, {.95f,.55f,.28f,.35f,.40f}, 41,6.5f,
 B_FM,{0,H,R,R, R,R,0,H, R,R,1,H, H,R,R,R}, 420,0,.42f,.44f,
 A_PLUCK,24,(S4(1,4,7,9)|S2(12,15)),.10f,
 L_SOFT,64,{24,H,H,H,H,H,R,R, 23,H,H,H,19,H,H,H, H,H,R,R,20,H,H,H, 19,H,H,H,H,H,H,H,
            24,H,H,H,H,H,R,R, 27,H,H,H,25,H,H,H, H,H,R,R,24,H,H,H, 23,H,H,H,H,H,H,H}, .15f,
 .22f,.03f,.80f,.65f,1.2f,.75f, {1,2,2,6,4,0,1,3}},
/* 37 ONE BIT: 120, A minor; bars 2, 6, 10, 12, 14, 16, 19 are where time starts, turns and stops */
[36] = {120,4,24,0,2, {{0,MIN},{-4,MA7},{3,MA7},{-2,SUS}},
 {S4(0,4,8,12),S2(4,12),EIGHTHS,S2(2,10),S4(1,6,9,14)}, {1,.65f,.35f,.45f,.30f}, 45,7.0f,
 B_PULSE,{0,R,12,R, 0,R,R,12, 0,R,12,R, 7,R,10,R}, 380,700,.40f,.42f,
 A_CHIP,24,ALL16,.060f,
 L_SUPER,64,{12,H,H,H,H,H,15,H, 19,H,H,H,17,H,15,H, 15,H,H,H,H,H,12,H, 8,H,H,H,H,H,H,H,
             15,H,H,H,H,H,19,H, 22,H,H,H,19,H,15,H, 17,H,H,H,H,H,14,H, 10,H,H,H,12,H,14,H}, .085f,
 .16f,.06f,.70f,.60f,1.1f,.65f, {2,4,2,4,6,2,0,6}},
/* 38 THREE LAMPS: 116, C minor, three voices that never land together */
[37] = {116,4,20,3,2, {{0,MIN},{5,MIN},{-4,MAJ},{-2,MAJ}},
 {S4(0,4,8,12),S2(4,12),S4(2,6,10,14),S2(6,14),S4(3,6,9,12)}, {1,.65f,.35f,.4f,.35f}, 45,7.0f,
 B_REESE,{0,H,R,0, R,R,0,H, R,0,R,R, 7,H,R,R}, 260,500,.35f,.44f,
 A_PLUCK,24,(S4(0,3,6,9)|S1(12)),.11f,
 L_SOFT,48,{12,H,H,H,H,H, 15,H,H,H,H,H, 19,H,H,H,H,H, 14,H,H,H,H,H, 17,H,H,H,H,H, 20,H,H,H,H,H, 10,H,H,H,H,H, 14,H,H,H,H,H}, .16f,
 .20f,.05f,.75f,.6f,1.1f,.65f, {2,4,2,4,2,0,0,8}},
/* 39 LIGHT IN THE WIND: 108, F sharp minor, wide and slow */
[38] = {108,4,20,-3,2, {{0,MIN},{-4,MA7},{3,MA7},{-2,SUS}},
 {S2(0,8),S1(12),EIGHTHS,S1(10),S2(3,11)}, {.95f,.5f,.30f,.4f,.30f}, 42,6.5f,
 B_SUB,{0,H,H,H, H,H,R,0, H,H,H,H, 7,H,10,H}, 280,0,.55f,.42f,
 A_BELL,24,S4(2,5,9,14),.11f,
 L_SOFT,64,{19,H,H,H,H,H,H,H, H,H,17,H,15,H,H,H, 12,H,H,H,H,H,H,H, H,H,H,H,10,H,12,H,
            15,H,H,H,H,H,H,H, H,H,17,H,19,H,H,H, 22,H,H,H,H,H,19,H, 17,H,H,H,14,H,H,H}, .17f,
 .24f,.03f,.82f,.65f,1.3f,.8f, {3,8,4,8,6,2,0,4}},
/* 40 TAILS OF TOMORROW: 124, D minor; from bar 2 every kick rewrites the picture */
[39] = {124,4,20,5,1, {{0,MIN},{-4,MAJ},{3,MAJ},{-2,MAJ}},
 {S4(0,4,8,12),S2(4,12),S4(2,6,10,14),S2(7,15),ALL16}, {1.05f,.65f,.4f,.35f,.16f}, 46,7.5f,
 B_ACID,{0,R,0,0, R,0,R,0, 0,R,0,0, R,0,12,R}, 420,900,.30f,.38f,
 A_CHIP,24,ALL16,.055f,
 L_SUPER,64,{12,H,H,H,15,H,H,H, 17,H,19,H,H,H,H,H, 20,H,H,H,19,H,15,H, 12,H,H,H,H,H,H,H,
             15,H,H,H,19,H,H,H, 22,H,24,H,H,H,H,H, 22,H,H,H,17,H,14,H, 10,H,H,H,H,H,H,H}, .085f,
 .15f,.06f,.70f,.6f,1.1f,.6f, {2,4,2,6,4,2,0,6}},
/* 41 ONE WAY LIGHT: 122, G minor, a round that only goes one way */
[40] = {122,4,20,-2,1, {{0,MIN},{3,MAJ},{-2,MAJ},{-4,MA7}},
 {S4(0,4,8,12),S2(4,12),S4(2,6,10,14),S2(6,14),S4(1,5,9,13)}, {1,.65f,.38f,.4f,.28f}, 46,7.0f,
 B_PULSE,{0,R,R,0, R,R,0,R, 0,R,R,0, R,12,R,R}, 400,800,.32f,.40f,
 A_PLUCK,24,ALL16,.075f,
 L_BELL,32,{12,H,15,H,19,H,22,H, 24,H,22,H,19,H,15,H, 12,H,14,H,17,H,20,H, 22,H,20,H,17,H,14,H}, .12f,
 .17f,.055f,.72f,.6f,1.1f,.65f, {0,4,2,4,4,2,0,4}},
/* 42 MISSING DRUM · D minor, five slots, alternating gaps after the first phrase */
[41] = {105,5,16,5,1, {{0,MI7},{-2,SUS},{-4,MA7},{-5,MIN}},
 {S2(0,12),S2(8,16),S4(2,6,10,14)|S1(18),S1(15),S4(3,7,11,17)}, {1,.56f,.35f,.45f,.72f}, 49,8,
 B_FM,{0,R,7,R, 12,H,R,7, R,0,3,R, 0,R,7,R, 10,H,7,R}, 660,2100,.37f,.42f,
 A_PLUCK,24,S4(4,7,8,16)|S2(10,19),.15f,
 L_BELL,40,{R,7,12,H,15,14,R,7,10,H, R,5,10,12,14,H,10,H,5,R,
            8,H,12,15,19,H,R,17,15,12, 7,R,10,H,14,12,R,5,7,H},.16f,
 .13f,.05f,.60f,.49f,.95f,.46f,{0,2,1,4,0,1,0,3}},
/* 43 BORROWED NORTH · A major, a descending answer on the fourth waltz bar */
[42] = {114,3,24,0,1, {{0,MA7},{-3,MI7},{5,MA7},{7,SUS}},
 {S1(0),S1(8),S2(3,7),S1(10),S2(5,11)}, {.64f,.36f,.24f,.38f,.34f}, 42,5,
 B_SUB,{0,H,H,H, 7,H,R,12, H,R,7,H}, 320,0,.58f,.4f,
 A_BELL,24,S4(0,3,6,8)|S1(10),.12f,
 L_SOFT,48,{16,H,19,21,H,23, 21,H,19,16,H,12, 17,H,21,16,H,14, 11,H,9,H,7,H,
            12,H,16,H,19,H, 21,23,24,H,21,H, 17,H,16,H,14,12, 14,H,H,11,H,H},.21f,
 .24f,.041f,1.0f,.57f,1.25f,.85f,{4,8,2,6,2,0,0,0}},
/* 44 THIRD SHORE · B minor, slow dub with the lead answering the downbeat */
[43] = {80,4,16,2,1, {{0,MI7},{5,MI7},{3,MA7},{-2,SUS}},
 {S2(0,11),S1(8),S4(1,5,9,13),S1(14),S2(6,15)}, {.88f,.57f,.3f,.37f,.38f}, 38,5.5f,
 B_SUB,{0,H,H,R, R,7,H,R, R,12,H,0, H,H,R,R}, 260,0,.55f,.54f,
 A_STAB,24,S2(2,10),.084f,
 L_SOFT,32,{R,R,14,H,15,H,19,17, R,12,H,10,12,H,H,R,
            R,15,H,19,22,H,19,H, 17,H,R,14,10,H,7,H},.22f,
 .21f,.037f,.75f,.70f,1.5f,.8f,{0,2,1,4,2,0,1,0}},
/* 45 AFTER THE UNDO · E minor, breakbeat, answer swaps the first two groups */
[44] = {168,4,24,-5,1, {{0,MIN},{3,MAJ},{-2,MAJ},{5,MIN}},
 {S4(0,6,10,15),S2(4,12),ALL16,S2(2,11),S4(3,7,9,14)}, {.94f,.94f,.34f,.53f,.34f}, 54,10,
 B_REESE,{0,H,R,7, R,R,0,H, 10,R,12,H, R,7,H,R}, 270,1750,.28f,.39f,
 A_PLUCK,36,S4(1,6,8,13),.13f,
 L_SUPER,32,{12,14,15,H,19,14,10,H, 7,H,10,12,15,H,14,10,
             19,14,10,H,12,14,15,H, 15,H,12,10,7,5,7,H},.099f,
 .115f,.085f,.375f,.44f,.77f,.38f,{1,1,0,3,4,0,0,4}},
/* 46 WILD TYPE · C sharp minor, seven-note phrase cutting across the grid */
[45] = {136,4,20,4,1, {{0,MIN},{-4,MAJ},{3,MAJ},{-2,MAJ}},
 {S4(0,4,8,12),S2(4,12),S4(2,6,10,14),S2(7,15),S2(3,11)}, {1,.70f,.31f,.48f,.32f}, 51,9,
 B_PULSE,{0,R,12,7, R,0,R,12, 0,R,7,R, 12,R,7,0}, 350,1900,.34f,.4f,
 A_CHIP,24,S4(0,3,6,9)|S2(12,14),.103f,
 L_PULSE,28,{12,19,15,14,12,R,7, 10,17,14,12,10,R,5,
             15,22,19,17,15,R,10, 14,17,15,12,10,7,R},.129f,
 .104f,.073f,.5f,.39f,.86f,.26f,{0,2,1,4,3,0,0,2}},
/* 47 SECOND RAIN · G minor, clipped sixteenths giving way to long glides */
[46] = {111,4,16,-2,1, {{0,MI7},{-5,MI7},{-4,MA7},{-2,SUS}},
 {S4(0,4,8,12),S1(12),S4(3,6,11,14),S1(7),S2(5,13)}, {.83f,.54f,.28f,.5f,.35f}, 43,6,
 B_FM,{0,R,R,12, R,R,7,H, 0,R,3,R, R,7,R,10}, 610,1430,.43f,.43f,
 A_PLUCK,24,S4(1,3,5,7)|S4(9,11,13,15),.135f,
 L_SOFT,32,{19,H,H,17,15,H,14,H, 12,H,H,H,7,10,12,H,
            20,H,19,17,15,H,H,12, 10,H,14,H,17,H,H,H},.20f,
 .18f,.046f,.625f,.64f,1.25f,.73f,{0,4,1,2,3,2,0,2}},
/* 48 QUORUM · F sharp minor, seven beats grouped 3 + 2 + 2 */
[47] = {147,7,14,-3,1, {{0,MIN},{1,MAJ},{-2,MAJ},{-5,MIN}},
 {S4(0,12,20,26),S2(8,16)|S1(24),EIGHTHS,S2(10,22),S4(3,7,15,19)}, {1,.7f,.31f,.57f,.41f}, 48,8,
 B_ACID,{0,R,0,12, R,7,0,R, 12,H,7,R, 0,R,12,R, 0,7,H,R, 0,R,12,7, 0,R,7,12}, 350,1250,.31f,.43f,
 A_STAB,24,S4(2,6,14,18)|S1(23),.074f,
 L_PULSE,56,{12,H,13,12,7,H, 10,12,13,H, 19,H,17,13, 13,H,17,20,17,13, 12,H,10,7, 8,10,12,H,
             10,H,14,17,14,H, 10,7,5,H, 10,H,14,17, 15,H,12,10,7,H, 8,H,7,5, 7,H,10,12},.115f,
 .12f,.06f,.75f,.45f,.7f,.3f,{0,2,0,4,3,0,1,2}},
/* 49 NEAR MISS · D major, harp answered by tremulous bells in 6/4 */
[48] = {118,6,12,5,1, {{0,MA7},{-3,MI7},{2,MI7},{7,SUS}},
 {S2(0,12),S2(8,20),S4(2,6,14,18),S1(22),S2(11,23)}, {.77f,.41f,.32f,.4f,.21f}, 44,7,
 B_SUB,{0,H,H,H, 7,H,R,R, 12,H,7,R, 0,H,H,R, 7,H,12,R, 7,H,R,R}, 300,0,.55f,.41f,
 A_PLUCK,24,S4(0,3,6,9)|S4(12,15,18,21),.17f,
 L_BELL,48,{16,H,14,12,7,H, 11,H,12,14,16,H, 9,H,12,16,19,H, 21,H,H,19,16,H,
            14,H,17,H,21,19, 17,H,16,14,12,H, 7,9,11,H,14,H, 19,H,14,H,11,H},.151f,
 .19f,.049f,.5f,.59f,1.21f,.68f,{0,3,1,2,2,1,0,1}},
/* 50 BURIED BELLS · E flat minor, three sources on separate subdivisions */
[49] = {87,4,16,6,2, {{0,MI7},{-2,SUS},{-4,MA7},{-5,MI7}},
 {S1(0),S1(8),S2(6,14),S1(15),S2(3,11)}, {1,.65f,.25f,.33f,.44f}, 39,4.9f,
 B_SUB,{0,H,H,H, H,H,R,R, 7,H,H,R, 12,H,R,R}, 300,0,.56f,.45f,
 A_BELL,24,S2(2,10)|S1(13),.105f,
 L_BELL,32,{R,R,7,H,H,H,15,H, R,R,14,H,H,H,12,H,
            R,R,10,H,H,H,17,H, R,R,19,H,H,H,14,H},.24f,
 .24f,.034f,1.25f,.64f,1.24f,.98f,{0,1,4,8,2,2,0,0}},
/* 51 THREE ENDINGS · A minor, three eight-beat variations per orbit */
[50] = {129,4,24,0,2, {{0,MIN},{-4,MA7},{3,MAJ},{-2,SUS}},
 {S4(0,4,8,12),S2(4,12),ALL16,S4(2,6,10,14),S4(1,5,11,15)}, {.98f,.72f,.28f,.55f,.29f}, 47,7.4f,
 B_REESE,{0,R,0,H, R,7,12,R, 0,H,R,7, 12,R,10,7}, 290,1600,.33f,.41f,
 A_BELL,36,S4(0,3,6,9)|S2(12,15),.091f,
 L_SUPER,48,{12,H,15,19,H,17,15,H, 10,H,12,15,H,14,12,H,
             15,H,19,22,H,20,19,H, 12,H,15,17,H,15,14,H,
             19,H,22,24,H,22,19,H, 17,H,15,14,H,10,12,H},.104f,
 .17f,.076f,.75f,.54f,.95f,.49f,{0,2,0,4,4,0,0,0}},
/* 52 TYPE FOUNDRY · A minor, straight filter house, one word a bar */
[51] = {126,4,16,0,1, {{0,MI7},{5,MI7},{-4,MA7},{-2,MAJ}},
 {S4(0,4,8,12),S2(4,12),S4(2,6,10,14)|S2(7,15),S4(2,6,10,14),S4(3,6,11,14)}, {1,.72f,.32f,.62f,.40f}, 50,8.5f,
 B_REESE,{0,R,R,0, R,12,R,0, R,0,R,7, 10,R,12,R}, 330,1700,.34f,.44f,
 A_STAB,24,S4(2,5,10,13),.105f,
 L_PULSE,32,{12,R,12,15,R,12,R,10, R,7,R,10,12,H,R,R, 12,R,12,15,R,17,R,15, R,19,17,15,14,H,R,R},.125f,
 .10f,.07f,.75f,.44f,.75f,.28f,{0,1,1,2,4,0,2,4}},
/* 53 SPEAKER WALL · F minor, big-room electro, cones first */
[52] = {130,4,16,-4,1, {{0,MIN},{0,MIN},{3,MAJ},{-2,MAJ}},
 {S4(0,4,8,12)|S1(15),S2(4,12),ALL16,S2(6,14),S4(3,7,10,13)}, {1,.80f,.34f,.55f,.45f}, 46,7.5f,
 B_FM,{0,0,R,12, 0,R,0,R, 0,0,R,10, R,12,7,3}, 780,2500,.40f,.46f,
 A_CHIP,24,S4(1,5,8,14),.09f,
 L_SUPER,32,{R,R,12,H,R,12,15,H, R,R,14,H,R,10,7,H, R,R,15,H,R,15,19,H, R,R,17,H,14,H,10,H},.115f,
 .08f,.08f,.75f,.40f,.7f,.25f,{0,2,1,3,4,0,2,6}},
/* 54 TRENCH RUN · D minor, sixteenth-note chase */
[53] = {140,4,20,5,1, {{0,MIN},{-4,MAJ},{-2,MAJ},{0,MIN}},
 {S4(0,4,8,12),S2(4,12),ALL16,S4(2,6,10,14),S2(7,15)}, {1,.72f,.32f,.62f,.42f}, 50,9,
 B_ACID,{0,0,12,0, 0,7,0,12, 0,0,10,0, 3,0,12,10}, 240,2300,.16f,.44f,
 A_PLUCK,24,S4(0,3,6,9)|S2(12,14),.11f,
 L_SUPER,32,{12,H,H,H,15,H,H,H, 19,H,17,H,15,H,14,H, 12,H,H,H,10,H,H,H, 14,H,15,H,17,H,19,H},.125f,
 .12f,.07f,.75f,.50f,.85f,.36f,{0,2,1,2,4,0,3,6}},
/* 55 IN MESH · C minor, mechanical, every part a different gear */
[54] = {120,4,16,3,1, {{0,MIN},{-2,MAJ},{-4,MA7},{-5,MIN}},
 {S4(0,4,8,12),S2(4,12),S4(0,3,6,9)|S2(12,14),S2(2,10),S4(1,5,9,13)|S4(3,7,11,15)}, {1,.60f,.36f,.42f,.40f}, 48,8,
 B_PULSE,{0,R,12,R, 0,R,7,R, 0,R,12,R, 3,R,5,7}, 300,1500,.42f,.44f,
 A_BELL,24,S4(0,3,6,9)|S1(12),.12f,
 L_PULSE,24,{12,19,15,12,R,10, 12,17,14,10,R,7, 12,15,20,19,R,15, 14,12,10,7,R,10},.12f,
 .10f,.06f,.50f,.42f,.8f,.30f,{0,3,1,2,1,0,0,4}},
/* 56 DOMINO DAY · G major, sunny piano-stab house */
[55] = {124,4,16,-2,1, {{0,MA7},{4,MI7},{-3,MI7},{5,MA7}},
 {S4(0,4,8,12),S2(4,12),S4(2,6,10,14)|S1(15),S4(2,6,10,14),S4(1,4,9,12)}, {1,.64f,.32f,.58f,.36f}, 49,8,
 B_PULSE,{0,R,R,12, R,R,7,R, 0,R,12,R, R,7,9,11}, 280,1300,.45f,.46f,
 A_STAB,36,S4(0,3,6,10)|S1(13),.10f,
 L_BELL,32,{16,H,14,R,11,H,14,R, 16,18,19,H,18,H,14,R, 16,H,14,R,11,H,9,R, 12,14,16,H,14,H,11,R},.17f,
 .15f,.06f,.75f,.44f,1.0f,.40f,{0,2,1,2,4,1,0,4}},
/* 57 CABLE SALAD · B minor, minimal, all of it in the details */
[56] = {122,4,16,2,2, {{0,MI7},{-4,MA7},{5,MI7},{-2,SUS}},
 {S4(0,4,8,12),S2(4,12),S4(1,3,6,9)|S4(11,14,15,7),S1(10),S4(3,6,11,13)}, {1,.52f,.36f,.44f,.52f}, 45,7,
 B_SUB,{0,R,0,R, R,12,R,R, 0,R,R,7, R,R,10,R}, 340,0,.45f,.50f,
 A_PLUCK,24,S4(2,5,8,11)|S1(14),.13f,
 L_SOFT,32,{R,R,R,R,14,H,12,H, R,R,R,R,15,H,19,H, R,R,R,R,17,H,14,H, R,R,12,H,10,H,7,H},.17f,
 .15f,.05f,.75f,.60f,1.1f,.55f,{0,2,1,4,0,0,2,4}},
/* 58 ROBOT CHORUS · E minor, stiff electro with a clap that means it */
[57] = {116,4,16,-5,1, {{0,MIN},{3,MAJ},{5,MIN},{-2,MAJ}},
 {S4(0,6,8,14),S2(4,12),EIGHTHS|S1(15),S1(14),S4(2,7,10,13)}, {1,.95f,.36f,.45f,.42f}, 51,9,
 B_FM,{0,R,0,12, R,0,R,10, 0,R,12,0, R,7,10,R}, 640,2300,.38f,.46f,
 A_CHIP,36,S4(0,2,6,8)|S2(11,14),.095f,
 L_PULSE,32,{12,12,R,15,R,12,10,R, 7,7,R,10,R,12,H,R, 17,17,R,15,R,12,10,R, 14,R,14,17,R,14,10,R},.135f,
 .08f,.07f,.75f,.38f,.6f,.22f,{0,0,1,2,4,1,2,4}},
/* 59 RUBBER · F major, bouncing, bass between the kicks */
[58] = {128,4,16,-4,1, {{0,MAJ},{-3,MIN},{5,MAJ},{7,MAJ}},
 {S4(0,4,8,12),S2(4,12),EIGHTHS,S4(2,6,10,14),S2(3,11)}, {1,.70f,.30f,.70f,.40f}, 52,9,
 B_PULSE,{R,R,0,R, R,R,12,R, R,R,0,R, R,R,12,7}, 420,1900,.36f,.52f,
 A_PLUCK,36,S4(0,3,6,8)|S2(11,14),.125f,
 L_PULSE,32,{12,R,16,R,19,R,16,R, 21,H,19,16,R,12,R,R, 17,R,21,R,24,R,21,R, 23,H,21,19,R,14,R,R},.12f,
 .11f,.07f,.75f,.42f,.8f,.30f,{0,2,1,1,4,0,2,4}},
/* 60 ONE SHEET · E flat major, jazzy chords that fold into each other */
[59] = {118,4,16,6,1, {{0,MA7},{-3,MI7},{2,MI7},{7,SUS}},
 {S4(0,4,8,12),S2(4,12),S4(2,5,10,13)|S1(15),S2(2,10),S4(3,7,9,14)}, {.95f,.58f,.34f,.46f,.36f}, 46,7,
 B_FM,{0,R,R,7, R,12,R,R, 0,R,R,7, R,9,11,R}, 520,1300,.42f,.44f,
 A_STAB,24,S2(3,9)|S1(14),.095f,
 L_SOFT,32,{16,H,14,H,H,11,R,R, 12,H,16,H,19,H,R,R, 17,H,16,H,H,12,R,R, 14,H,17,H,16,H,14,H},.19f,
 .18f,.05f,.75f,.52f,1.2f,.55f,{0,2,1,2,4,0,0,2}},
/* 61 ONE SEED · D major, builds a layer at a time and opens at the end */
[60] = {122,4,16,5,1, {{0,MAJ},{-3,MI7},{5,MA7},{7,MAJ}},
 {S4(0,4,8,12),S2(4,12),S4(2,6,10,14)|S4(3,7,11,15),S4(2,6,10,14),S2(6,13)}, {.96f,.66f,.28f,.56f,.34f}, 48,7.5f,
 B_REESE,{0,H,R,0, R,0,H,R, 0,H,R,7, R,12,H,R}, 300,1250,.36f,.42f,
 A_PLUCK,36,S4(0,2,5,7)|S4(8,10,13,15),.125f,
 L_SUPER,32,{12,H,H,14,16,H,H,H, 19,H,16,H,14,H,H,H, 17,H,H,16,14,H,H,H, 14,H,16,H,19,H,21,H},.125f,
 .19f,.07f,.75f,.55f,1.1f,.60f,{2,6,4,6,8,2,0,4}},
/* 62 NAVE · D minor, full organ, a slow procession */
[61] = {88,4,12,5,1, {{0,MIN},{-4,MAJ},{3,MAJ},{-2,SUS}},
 {S2(0,8),S1(12),S4(4,6,12,14),0,S2(7,15)}, {.95f,.55f,.24f,0,.34f}, 40,5,
 B_REESE,{0,H,H,H, H,H,H,H, 0,H,H,H, 7,H,12,H}, 260,700,.30f,.46f,
 A_BELL,24,S4(0,4,8,12)|S2(6,14),.10f,
 L_SOFT,32,{12,H,H,H,15,H,14,H, 12,H,H,H,8,H,H,H, 10,H,H,H,15,H,19,H, 17,H,H,14,17,H,H,H},.21f,
 .30f,.06f,.75f,.62f,1.3f,1.0f,{0,3,2,0,4,0,2,1}},
/* 63 MONOLITHS · C minor, half-time, drums the size of the stones */
[62] = {100,4,16,3,2, {{0,MIN},{-4,MAJ},{-2,MAJ},{0,MIN}},
 {S2(0,10),S1(8),EIGHTHS,S1(14),S4(3,6,11,13)}, {1,1,.26f,.36f,.55f}, 36,4.5f,
 B_REESE,{0,H,H,H, H,H,R,0, H,H,H,H, 3,H,-2,H}, 200,900,.34f,.50f,
 A_PLUCK,24,S4(0,3,6,8)|S2(11,14),.10f,
 L_SUPER,32,{12,H,H,H,H,H,7,H, 15,H,H,H,14,H,12,H, 8,H,H,H,12,H,15,H, 14,H,H,H,10,H,14,H},.13f,
 .22f,.055f,.75f,.55f,1.1f,.75f,{0,2,3,4,5,0,2,4}},
/* 64 LEVIATHAN · F sharp minor, a slow heart under whale song */
[63] = {84,4,12,-3,1, {{0,MI7},{-4,MA7},{5,MI7},{3,MA7}},
 {S2(0,3),S1(8),S4(2,6,10,14),S1(15),S2(7,11)}, {1,.52f,.26f,.32f,.38f}, 37,5.5f,
 B_SUB,{0,H,H,0, H,H,H,H, R,R,7,H, H,H,12,H}, 280,0,.58f,.50f,
 A_BELL,36,S4(1,4,9,12),.085f,
 L_SOFT,48,{12,H,19,H,H,H,H,15, H,H,17,H,14,H,H,H, 24,H,H,22,H,19,H,H, 15,H,H,H,17,H,12,H, 14,H,H,19,H,H,H,H, 10,H,12,H,H,H,R,R},.23f,
 .24f,.045f,.75f,.68f,1.4f,.95f,{0,2,1,4,3,0,1,0}},
/* 65 BABEL · E minor, a climbing arpeggio that never arrives */
[64] = {132,4,20,-5,1, {{0,MIN},{3,MAJ},{5,MIN},{7,MIN}},
 {S4(0,4,8,12),S2(4,12),S4(2,6,10,14)|S4(3,7,11,15),S4(2,6,10,14),S2(7,13)}, {1,.68f,.28f,.55f,.40f}, 47,8,
 B_PULSE,{0,R,0,12, R,0,R,7, 0,R,0,12, R,7,10,12}, 260,1500,.36f,.45f,
 A_PLUCK,36,ALL16,.125f,
 L_SUPER,64,{12,H,14,H,15,H,17,H, 15,H,17,H,19,H,22,H, 17,H,19,H,20,H,24,H, 19,H,22,H,26,H,24,H,
             12,H,H,H,19,H,H,H, 15,H,H,H,22,H,H,H, 17,H,H,H,24,H,H,H, 19,H,H,H,26,H,H,H},.115f,
 .16f,.06f,.75f,.52f,1.0f,.60f,{1,4,2,4,6,1,0,4}},
/* 66 INK MOUNTAIN · A minor pentatonic, plucked, mostly silence */
[65] = {76,4,11,0,2, {{0,SUS},{-4,MA7},{3,SUS},{-2,SUS}},
 {S1(0),S2(4,12),S2(6,14),0,S4(3,8,11,15)}, {.85f,.32f,.20f,0,.46f}, 41,5,
 B_SUB,{0,H,H,H, H,H,R,R, 7,H,H,H, H,H,R,R}, 260,0,.55f,.42f,
 A_BELL,24,S2(3,10),.07f,
 L_BELL,44,{12,H,H,15,17,H,H,H, 19,H,17,15,12,H,H,H, 10,H,12,H,H,15,H,H, 7,H,H,10,12,H,H,H, 19,H,22,H,24,H,19,H, 17,H,12,H},.27f,
 .19f,.04f,1.5f,.60f,1.4f,1.0f,{1,2,3,0,2,1,0,0}},
/* 67 WORLDBREAK · F minor, half-time, everything at once */
[66] = {140,4,20,-4,1, {{0,MIN},{-4,MAJ},{3,MAJ},{-2,MAJ}},
 {S2(0,6)|S1(10),S1(8),ALL16,S2(4,12),S4(3,7,13,15)}, {1,1,.30f,.42f,.50f}, 42,6,
 B_REESE,{0,H,H,0, H,R,0,H, R,0,H,H, 0,H,3,7}, 220,2100,.42f,.52f,
 A_STAB,24,S4(0,6,10,14),.085f,
 L_SUPER,32,{12,H,H,H,15,H,H,H, 19,H,H,H,20,H,19,H, 15,H,H,H,19,H,H,H, 22,H,H,H,19,H,17,H},.135f,
 .16f,.08f,.75f,.48f,.9f,.60f,{0,2,3,4,4,0,4,6}},
/* 68 SILK · G minor, warm and slow-footed */
[67] = {104,4,14,-2,1, {{0,MI7},{5,MI7},{-4,MA7},{-2,MAJ}},
 {S4(0,4,8,12),S2(4,12),S4(2,6,10,14)|S2(7,15),S2(6,14),S4(3,6,11,14)}, {.92f,.50f,.26f,.40f,.44f}, 43,6.5f,
 B_SUB,{0,H,R,0, R,H,7,H, 0,H,R,12, R,10,7,H}, 320,0,.52f,.48f,
 A_PLUCK,24,S4(1,4,7,10)|S1(13),.115f,
 L_SOFT,32,{19,H,H,17,H,15,14,H, 17,H,H,H,12,H,H,H, 15,H,H,14,H,12,10,H, 14,H,17,H,H,H,R,R},.21f,
 .20f,.05f,.75f,.60f,1.2f,.75f,{0,2,1,3,4,0,1,0}},
/* 69 ASTROLABE · B minor in six, clockwork and choir */
[68] = {108,6,12,2,1, {{0,MIN},{-4,MAJ},{5,MIN},{-2,MAJ}},
 {S2(0,12),S2(8,20),S4(2,6,14,18)|S2(10,22),S1(22),S4(4,10,16,22)}, {1,.50f,.26f,.32f,.42f}, 42,6,
 B_FM,{0,H,H,R, 7,H,R,12, H,R,7,H, 0,H,H,R, 7,H,R,12, H,10,7,H}, 420,900,.40f,.42f,
 A_BELL,36,EIGHTHS&0x00FFFFFFu,.105f,
 L_SUPER,48,{12,H,H,H,14,H, 15,H,H,H,19,H, 15,H,H,H,12,H, 8,H,12,H,15,H, 17,H,H,H,20,H, 19,H,H,H,17,H, 14,H,H,H,17,H, 22,H,H,H,H,H},.115f,
 .24f,.055f,.50f,.60f,1.2f,.85f,{0,2,1,3,4,0,0,2}},
/* 70 MANIFESTO · B flat minor, hard edges */
[69] = {126,4,16,1,1, {{0,MIN},{0,MIN},{1,MAJ},{-2,MIN}},
 {S4(0,4,8,12),S2(4,12),S4(2,6,10,14)|S2(9,15),S2(2,10),S4(3,6,10,15)}, {1,.85f,.34f,.42f,.58f}, 50,9,
 B_FM,{0,R,0,R, 0,12,R,0, R,0,R,1, 0,R,13,12}, 720,2300,.42f,.46f,
 A_STAB,24,S2(3,6)|S1(11),.115f,
 L_PULSE,32,{12,R,R,13,R,R,12,R, 7,R,8,R,R,12,R,R, 13,R,R,17,R,R,13,R, 12,H,10,R,8,R,7,R},.125f,
 .08f,.09f,.75f,.42f,.7f,.32f,{0,0,2,2,1,0,1,4}},
/* 71 TEN THOUSAND LANTERNS · D major, let go */
[70] = {112,4,18,5,1, {{0,MAJ},{7,MAJ},{-3,MIN},{5,MA7}},
 {S4(0,4,8,12),S2(4,12),S4(2,6,10,14)|S4(3,7,11,15),S4(2,6,10,14),S2(6,13)}, {.92f,.60f,.24f,.42f,.34f}, 45,7,
 B_REESE,{0,H,H,0, H,R,0,H, 0,H,H,0, H,R,7,12}, 280,900,.32f,.44f,
 A_BELL,36,S4(0,3,6,8)|S2(11,14),.115f,
 L_SUPER,64,{16,H,H,H,14,H,16,H, 19,H,H,H,14,H,H,H, 16,H,H,H,12,H,16,H, 21,H,H,19,16,H,H,H,
             16,H,H,H,19,H,24,H, 23,H,H,H,19,H,14,H, 21,H,H,H,24,H,21,H, 19,H,17,H,16,H,14,H},.13f,
 .24f,.055f,.75f,.60f,1.2f,.85f,{4,6,4,8,8,2,0,2}},
/* 72 LATHE: AHX module, A minor. Only the clock is used here, the notes are in tools/make-ahx.py */
[71] = {750.0*1/7,4,16,0,1},
/* 73 GLENZ: AHX module, E minor. Only the clock is used here, the notes are in tools/make-ahx.py */
[72] = {750.0*1/5,4,20,0,1},
/* 74 KEFRENS SILK: AHX module, C minor. Only the clock is used here, the notes are in tools/make-ahx.py */
[73] = {750.0*1/6,4,16,0,1},
/* 75 SNAKE CHARMER: AHX module, F major. Only the clock is used here, the notes are in tools/make-ahx.py */
[74] = {750.0*2/11,4,16,0,1},
/* 76 SIX PLANES: AHX module, G minor. Only the clock is used here, the notes are in tools/make-ahx.py */
[75] = {750.0*2/13,4,16,0,1},
/* 77 MINTERMS: AHX module, A phrygian. Only the clock is used here, the notes are in tools/make-ahx.py */
[76] = {750.0*3/17,4,16,0,1},
/* 78 TRACKER: AHX module, A minor. Only the clock is used here, the notes are in tools/make-ahx.py */
[77] = {750.0*1/6,4,16,0,1},
/* 79 SLOW SOUND: AHX module, D major. Only the clock is used here, the notes are in tools/make-ahx.py */
[78] = {750.0*1/8,4,12,0,1},
/* 80 PROCESSION · D minor, a march, drums first */
[79] = {108,4,16,5,2, {{0,MIN},{-4,MAJ},{-2,MAJ},{0,MIN}},
 {S4(0,4,8,12),S2(4,12)|S1(14),S4(2,6,10,14)|S1(15),0,S4(2,3,6,7)|S4(10,11,14,15)}, {1,.95f,.22f,0,.62f}, 40,5.5f,
 B_REESE,{0,H,H,0, 0,H,H,H, 0,H,H,0, 0,H,-2,H}, 200,800,.32f,.50f,
 A_NONE,24,0,0,
 L_SUPER,64,{12,H,H,H,H,H,14,H, 15,H,H,H,12,H,H,H, 8,H,H,H,H,H,10,H, 12,H,H,H,15,H,H,H, 14,H,H,H,H,H,12,H, 10,H,H,H,14,H,17,H, 19,H,H,H,17,H,15,H, 14,H,H,H,H,H,H,H},.145f,
 .24f,.05f,.75f,.45f,1.0f,.85f,{0,1,2,0,0,2,0,4}},
/* 81 VIADUCT · E minor, wheels on rails */
[80] = {136,4,18,-5,1, {{0,MIN},{3,MAJ},{-2,MAJ},{5,MIN}},
 {S4(0,4,8,12),S2(4,12),ALL16,S2(2,10),S4(1,3,9,11)|S2(6,14)}, {1,.70f,.38f,.40f,.52f}, 45,7.5f,
 B_REESE,{0,0,R,0, 0,R,0,0, 0,0,R,0, 7,R,10,12}, 230,1300,.34f,.46f,
 A_PLUCK,24,S4(0,2,3,6)|S4(8,10,11,14),.11f,
 L_SUPER,32,{12,H,H,H,H,H,15,H, 14,H,H,H,10,H,H,H, 14,H,H,H,17,H,14,H, 12,H,H,H,8,H,12,H},.125f,
 .19f,.055f,.75f,.52f,1.0f,.65f,{0,2,1,4,2,0,2,4}},
/* 82 LIGHTHOUSE · B minor, the sea has the tempo */
[81] = {72,4,10,2,2, {{0,MIN},{-4,MA7},{5,MI7},{-2,SUS}},
 {S1(0),S1(8),S2(6,14),0,S2(3,11)}, {1,.42f,.18f,0,.30f}, 34,3.6f,
 B_SUB,{0,H,H,H, H,H,H,H, H,H,R,R, 7,H,H,H}, 240,0,.60f,.52f,
 A_BELL,24,S1(0)|S1(10),.10f,
 L_SOFT,40,{12,H,H,H,H,H,19,H, H,H,17,H,14,H,H,H, 15,H,H,H,12,H,H,H, 10,H,14,H,H,H,H,H, 12,H,H,H,H,H,H,H},.23f,
 .30f,.045f,1.0f,.66f,1.4f,1.0f,{0,2,2,0,4,0,0,1}},
/* 83 TWO CITIES · C minor, everything leans on beat 29 */
[82] = {128,4,16,3,2, {{0,MIN},{1,MAJ},{-2,MIN},{0,MIN}},
 {S4(0,4,8,12),S2(4,12),ALL16,S4(2,6,10,14),S4(3,7,11,15)}, {1,.86f,.30f,.44f,.50f}, 44,7,
 B_ACID,{0,0,R,0, 12,0,0,R, 0,0,1,0, R,0,12,13}, 200,1900,.20f,.48f,
 A_STAB,24,S1(0)|S1(6),.12f,
 L_SUPER,32,{12,H,H,H,13,H,12,H, 7,H,H,H,H,H,H,H, 13,H,H,H,17,H,13,H, 12,H,H,H,H,H,8,H},.13f,
 .17f,.075f,.75f,.46f,.8f,.50f,{0,2,1,2,4,0,2,4}},
/* 84 PENDULUM · G major to E minor, phases like the balls */
[83] = {112,4,16,-2,2, {{0,MA7},{-3,MI7},{5,MA7},{2,MI7}},
 {S4(0,4,8,12),S2(4,12),S4(2,6,10,14),0,S4(0,5,10,15)}, {.95f,.42f,.24f,0,.46f}, 41,6,
 B_SUB,{0,H,H,R, 7,H,R,0, H,H,R,12, H,R,7,H}, 300,0,.54f,.46f,
 A_BELL,36,S4(0,3,6,9)|S2(12,15),.13f,
 L_BELL,48,{16,H,H,H,19,H, H,H,14,H,H,H, 12,H,H,H,16,H, H,H,11,H,H,H, 14,H,H,H,18,H, H,H,21,H,H,H, 19,H,H,H,14,H, H,H,16,H,H,H},.21f,
 .23f,.05f,.75f,.62f,1.3f,.90f,{0,4,2,0,2,0,0,1}},
/* 85 BELL · F minor, a bar is one stroke */
[84] = {92,4,12,-4,1, {{0,MIN},{-4,MAJ},{3,MAJ},{-2,SUS}},
 {S1(0),S1(8),S4(4,6,12,14),0,S2(10,15)}, {1,.75f,.22f,0,.42f}, 35,3.4f,
 B_REESE,{0,H,H,H, H,H,H,H, 0,H,H,H, H,H,7,H}, 190,700,.30f,.50f,
 A_BELL,12,S2(0,8),.20f,
 L_BELL,48,{12,H,H,H,19,H,H,H, 8,H,H,H,15,H,H,H, 10,H,H,H,19,H,H,H, 10,H,H,H,17,H,H,H, 24,H,H,H,19,H,15,H, 20,H,H,H,15,H,12,H},.26f,
 .28f,.05f,1.5f,.60f,1.4f,1.0f,{0,2,3,0,4,1,0,0}},
/* 86 BLACK SUN · A minor, half the tune is waiting */
[85] = {116,4,16,0,2, {{0,MIN},{-4,MAJ},{5,MIN},{-5,MAJ}},
 {S2(0,10),S1(8),EIGHTHS,S1(14),S4(2,5,11,13)}, {1,1,.24f,.34f,.60f}, 37,4.6f,
 B_REESE,{0,H,H,H, 0,H,R,0, H,H,H,H, 7,H,8,H}, 200,1200,.36f,.52f,
 A_PLUCK,24,S4(0,3,6,10)|S1(13),.10f,
 L_SUPER,32,{12,H,H,H,H,H,H,H, 8,H,H,H,12,H,15,H, 17,H,H,H,H,H,12,H, 16,H,H,H,H,H,11,H},.145f,
 .25f,.055f,.75f,.55f,1.1f,.95f,{0,4,2,8,2,0,4,4}},
/* 87 GIANT · C sharp minor, each kick is a foot */
[86] = {96,4,16,4,2, {{0,MIN},{1,MAJ},{-4,MAJ},{-2,MAJ}},
 {S2(0,8),S2(4,12),S4(2,6,10,14),S1(14),S2(7,15)}, {1,.90f,.26f,.36f,.50f}, 33,3.2f,
 B_REESE,{0,H,H,H, R,R,0,H, 0,H,H,H, R,0,12,R}, 170,1500,.40f,.54f,
 A_STAB,12,S2(3,11),.11f,
 L_SUPER,32,{12,H,H,H,13,H,H,H, 8,H,H,H,H,H,7,H, 15,H,H,H,13,H,12,H, 10,H,H,H,14,H,17,H},.14f,
 .20f,.06f,.75f,.48f,.9f,.80f,{0,2,2,4,4,0,4,2}},
/* 88 ARCHIVE · F sharp minor, clerks and dust */
[87] = {104,4,14,-3,2, {{0,MI7},{-4,MA7},{5,MI7},{-2,SUS}},
 {S4(0,4,8,12),S2(4,12),S4(2,6,10,14)|S2(7,15),0,S4(3,6,9,11)|S1(14)}, {.95f,.55f,.26f,0,.55f}, 42,6.5f,
 B_SUB,{0,H,R,0, R,7,H,R, 0,H,R,12, R,10,7,R}, 310,0,.52f,.48f,
 A_PLUCK,24,S4(0,3,5,8)|S4(10,11,13,15),.11f,
 L_BELL,32,{12,H,H,15,H,H,19,H, 17,H,H,H,12,H,H,H, 14,H,H,17,H,H,20,H, 19,H,H,H,14,H,10,H},.20f,
 .20f,.05f,.75f,.60f,1.2f,.85f,{0,2,1,0,2,0,0,2}},
/* 89 ENGINE · A minor, four exhausts to the turn */
[88] = {144,4,20,0,1, {{0,MIN},{0,MIN},{3,MAJ},{-2,MAJ}},
 {S4(0,4,8,12),S2(4,12),ALL16,S2(2,10),S4(1,3,5,7)|S4(9,11,13,15)}, {1,.72f,.36f,.44f,.40f}, 43,7.5f,
 B_REESE,{0,0,R,0, 0,0,R,0, 0,0,R,0, 0,3,R,-2}, 220,1500,.34f,.50f,
 A_STAB,24,S2(2,10)|S1(13),.10f,
 L_SUPER,32,{12,H,H,H,15,H,12,H, 19,H,H,H,H,H,17,H, 15,H,H,H,19,H,15,H, 14,H,H,H,10,H,14,H},.13f,
 .14f,.065f,.75f,.45f,.8f,.50f,{0,2,1,2,3,0,2,4}},
/* 90 LAUNCH · D minor, a horn and a very slow hull */
[89] = {84,4,12,5,2, {{0,MIN},{-4,MAJ},{-2,MAJ},{0,SUS}},
 {S2(0,10),S1(8),S4(2,6,10,14),0,S4(4,7,12,15)}, {1,.95f,.20f,0,.60f}, 34,3.6f,
 B_REESE,{0,H,H,H, H,H,H,H, 0,H,H,H, H,H,-2,H}, 170,700,.34f,.54f,
 A_BELL,12,S2(0,8),.12f,
 L_SUPER,32,{12,H,H,H,H,H,H,H, 7,H,H,H,12,H,14,H, 15,H,H,H,H,H,14,H, 10,H,H,H,H,H,H,H},.15f,
 .28f,.045f,1.0f,.52f,1.2f,1.0f,{0,2,3,0,4,0,2,0}},
/* 91 STAIRWELL · G minor in three, down and down */
[90] = {132,3,24,-2,2, {{0,MIN},{-2,MAJ},{-4,MA7},{-5,MAJ}},
 {S1(0),S2(4,8),S2(2,6)|S1(10),0,S4(1,5,7,11)}, {1,.42f,.30f,0,.42f}, 42,6,
 B_SUB,{0,H,H,H, 7,H,R,R, 12,H,7,H}, 320,0,.50f,.48f,
 A_BELL,36,S4(0,2,4,6)|S2(8,10),.125f,
 L_BELL,48,{24,H,22,H,20,H, 19,H,17,H,15,H, 22,H,20,H,19,H, 17,H,15,H,14,H, 20,H,19,H,17,H, 15,H,14,H,12,H, 18,H,H,H,14,H, 18,H,21,H,H,H},.19f,
 .20f,.05f,.75f,.58f,1.2f,.90f,{0,4,2,0,4,0,0,2}},
/* 92 MILLS · E major, wide air */
[91] = {98,4,14,-5,2, {{0,MA7},{5,MA7},{-3,MI7},{7,SUS}},
 {S4(0,4,8,12),S2(4,12),S4(2,6,10,14)|S2(3,11),S2(6,14),S2(7,13)}, {.92f,.46f,.24f,.36f,.36f}, 42,6.5f,
 B_REESE,{0,H,H,H, H,H,0,H, 7,H,H,H, H,H,12,H}, 240,800,.30f,.44f,
 A_PLUCK,36,S4(0,3,6,8)|S2(11,14),.115f,
 L_SOFT,32,{16,H,H,H,H,H,19,H, 23,H,H,H,21,H,19,H, 21,H,H,H,H,H,16,H, 18,H,H,H,H,H,H,H},.22f,
 .27f,.05f,.75f,.62f,1.3f,.95f,{0,4,2,4,6,1,0,1}},
/* 93 PRESS · B minor, sheets per minute */
[92] = {138,4,18,2,1, {{0,MIN},{0,MIN},{-4,MAJ},{-2,MAJ}},
 {S4(0,4,8,12),S2(4,12),S4(0,2,4,6)|S4(8,10,12,14)|S2(7,15),S4(2,6,10,14),S4(1,4,9,12)|S2(6,14)}, {1,.80f,.36f,.40f,.60f}, 47,8.5f,
 B_FM,{0,R,0,12, R,0,R,0, 0,R,0,10, R,12,0,R}, 700,2300,.36f,.46f,
 A_CHIP,24,S4(0,3,6,9)|S2(11,14),.085f,
 L_PULSE,32,{12,R,15,R,12,R,19,17, R,15,R,12,R,10,R,R, 8,R,12,R,15,R,14,12, R,10,R,14,R,17,H,R},.13f,
 .10f,.075f,.75f,.42f,.7f,.35f,{0,2,1,3,1,0,2,4}},
/* 94 UMBRELLAS · A minor, rain on cloth */
[93] = {92,4,16,0,2, {{0,MI7},{5,MI7},{-4,MA7},{-5,MAJ}},
 {S2(0,10),S2(4,12),ALL16,0,S4(3,6,11,15)}, {.90f,.52f,.30f,0,.44f}, 41,6,
 B_SUB,{0,H,H,R, 7,H,R,0, H,H,R,12, H,R,7,H}, 300,0,.52f,.46f,
 A_PLUCK,36,S4(0,2,5,7)|S4(8,11,12,14),.12f,
 L_SOFT,32,{19,H,H,17,15,H,H,H, 14,H,12,H,H,H,H,H, 15,H,H,17,19,H,H,H, 20,H,H,H,16,H,H,H},.21f,
 .22f,.05f,.75f,.60f,1.2f,.90f,{1,3,0,0,3,1,0,2}},
/* 95 CARD STUNT · C minor, stands and drums */
[94] = {124,4,16,3,1, {{0,MIN},{3,MAJ},{-2,MAJ},{5,MIN}},
 {S4(0,4,8,12)|S1(14),S2(4,12),EIGHTHS,S1(14),S4(2,3,6,10)|S4(8,11,13,15)}, {1,1,.26f,.36f,.66f}, 44,6.5f,
 B_REESE,{0,H,R,0, R,0,H,R, 0,H,R,0, 7,R,10,12}, 240,1500,.36f,.48f,
 A_STAB,24,S2(0,6)|S1(12),.10f,
 L_SUPER,32,{12,H,12,15,H,H,19,H, 19,H,17,15,H,H,H,H, 14,H,14,17,H,H,22,H, 20,H,19,17,H,H,14,H},.135f,
 .15f,.07f,.75f,.46f,.8f,.60f,{0,0,2,2,1,2,3,4}},
/* 96 THUNDER · E minor, half-time, the snare is the weather */
[95] = {76,4,11,-5,2, {{0,MIN},{-4,MA7},{1,MAJ},{0,MIN}},
 {S2(0,11),S1(8),S2(6,14),0,S1(13)}, {.95f,1.25f,.16f,0,.40f}, 32,3.0f,
 B_SUB,{0,H,H,H, H,H,H,H, H,H,H,H, R,R,7,H}, 200,0,.60f,.58f,
 A_NONE,24,0,0,
 L_SOFT,44,{12,H,H,H,H,H,H,H, 15,H,H,H,14,H,H,H, 8,H,H,H,H,H,12,H, 11,H,H,H,H,H,H,H, 13,H,H,H,17,H,H,H, 12,H,H,H},.21f,
 .32f,.04f,1.0f,.64f,1.4f,1.1f,{0,0,2,0,3,1,0,2}},
/* 97 SENTENCE · D major, climbs until it can be read */
[96] = {112,4,15,5,2, {{0,MAJ},{-3,MI7},{5,MA7},{7,SUS}},
 {S4(0,4,8,12),S2(4,12),S4(2,6,10,14)|S4(3,7,11,15),S4(2,6,10,14),S2(6,13)}, {.96f,.66f,.26f,.44f,.36f}, 44,7,
 B_REESE,{0,H,R,0, H,R,0,H, 0,H,R,7, H,R,12,H}, 260,1100,.34f,.46f,
 A_PLUCK,36,S4(0,3,6,8)|S4(10,11,13,14),.12f,
 L_SUPER,60,{12,H,H,H,14,H,H,H, 16,H,H,H,H,H,14,H, 12,H,H,H,16,H,H,H, 19,H,H,H,H,H,16,H, 17,H,H,H,21,H,H,H, 24,H,H,H,H,H,21,H, 19,H,H,H,24,H,H,H, 26,H,H,H},.13f,
 .24f,.05f,.75f,.55f,1.1f,.85f,{2,4,3,6,8,1,0,2}},
/* 98 ORRERY */
[97] = {108,4,16,5,1, {{0,MI7},{-4,MA7},{3,SUS},{-2,MAJ}},
 {S2(0,10),S2(4,12),EIGHTHS,S1(14),S2(1,9)}, {.95f,.59f,.31f,.39f,.31f}, 40,7,
 B_FM,{0,R,R,7,R,R,R,R,12,R,0,R,R,R,R,7}, 290,1350,.37f,.43f,
 A_PLUCK,24,S4(0,3,8,11),.102f,
 L_BELL,32,{12,H, 19,H, 14,R, 15,H, 10,H, 7,H, 5,H, 10,R, 19,H, 12,H, 10,H, 5,H, 7,R, 10,H, 15,H, 14,H},.13f,
 .16f,.052f,.75f,.52f,1.0f,.56f,{0,2,1,4,2,0,0,0}},
/* 99 FAULT LINES */
[98] = {156,4,24,-5,1, {{0,MI7},{3,MA7},{-2,SUS},{5,MIN}},
 {S4(0,6,10,15),S2(4,12),EIGHTHS,S1(14),S2(2,10)}, {.95f,.59f,.31f,.39f,.31f}, 41,7,
 B_REESE,{0,R,R,R,7,R,R,R,12,R,R,0,R,R,R,10}, 321,1350,.37f,.43f,
 A_STAB,24,S4(0,4,8,12),.102f,
 L_SUPER,32,{7,H, 10,R, 12,H, 15,H, 14,H, 10,H, 5,R, 3,H, 10,H, 7,H, 3,H, 5,R, 10,H, 14,H, 15,H, 12,H},.13f,
 .16f,.052f,.375f,.52f,1.0f,.56f,{0,2,1,4,2,0,0,1}},
/* 100 PAPER NAUTILUS */
[99] = {93,4,12,0,1, {{0,MI7},{-4,MA7},{3,SUS},{-2,MAJ}},
 {S2(0,11),S2(4,12),EIGHTHS,S1(14),S2(3,11)}, {.95f,.59f,.31f,.39f,.31f}, 42,7,
 B_SUB,{0,H,H,R,R,7,R,R,12,H,R,R,0,R,R,7}, 352,1350,.37f,.43f,
 A_BELL,24,S4(0,5,8,13),.102f,
 L_SOFT,32,{19,R, 15,H, 14,H, 12,H, 7,H, 10,R, 8,H, 5,H, 15,H, 19,H, 5,R, 8,H, 10,H, 7,H, 12,H, 14,R},.13f,
 .16f,.052f,.625f,.52f,1.0f,.56f,{0,2,1,4,2,0,0,2}},
/* 101 BLIND PRINT */
[100] = {132,4,20,3,1, {{0,MI7},{3,MA7},{-2,SUS},{5,MIN}},
 {S4(0,4,8,12),S2(4,12),EIGHTHS,S1(14),S2(4,12)}, {.95f,.59f,.31f,.39f,.31f}, 43,7,
 B_PULSE,{0,R,R,7,R,R,R,R,12,R,R,R,R,0,R,10}, 383,1350,.37f,.43f,
 A_CHIP,24,S4(0,3,8,14),.102f,
 L_PULSE,32,{12,H, 7,H, 15,H, 19,H, 10,R, 14,H, 17,H, 12,H, 7,H, 12,R, 12,H, 17,H, 14,H, 10,H, 19,R, 15,H},.13f,
 .16f,.052f,.50f,.52f,1.0f,.56f,{0,2,1,4,2,0,0,3}},
/* 102 UNDERTOW */
[101] = {84,4,12,-2,1, {{0,MI7},{-4,MA7},{3,SUS},{-2,MAJ}},
 {S1(0),S2(4,12),EIGHTHS,S1(14),S2(1,13)}, {.95f,.59f,.31f,.39f,.31f}, 44,7,
 B_SUB,{0,H,H,R,7,R,R,R,12,H,0,R,R,R,R,7}, 414,1350,.37f,.43f,
 A_PLUCK,24,S4(0,4,8,11),.102f,
 L_SOFT,32,{10,H, 12,H, 17,H, 15,R, 14,H, 7,H, 5,H, 3,H, 12,R, 10,H, 3,H, 5,H, 7,H, 14,R, 15,H, 17,H},.13f,
 .16f,.052f,.75f,.52f,1.0f,.56f,{0,2,1,4,2,0,0,0}},
/* 103 RELAY */
[102] = {142,4,20,2,1, {{0,MI7},{3,MA7},{-2,SUS},{5,MIN}},
 {S4(0,4,9,12),S2(4,12),EIGHTHS,S1(14),S2(2,14)}, {.95f,.59f,.31f,.39f,.31f}, 45,7,
 B_ACID,{0,R,R,R,R,7,R,R,12,R,R,0,R,R,R,10}, 445,1350,.37f,.43f,
 A_STAB,24,S4(0,5,8,12),.102f,
 L_PULSE,32,{7,H, 12,H, 10,R, 14,H, 15,H, 19,H, 17,H, 10,R, 12,H, 7,H, 10,H, 17,H, 19,R, 15,H, 14,H, 10,H},.13f,
 .16f,.052f,.375f,.52f,1.0f,.56f,{0,2,1,4,2,0,0,1}},
/* 104 CROWN GLASS */
[103] = {117,4,16,6,1, {{0,MI7},{-4,MA7},{3,SUS},{-2,MAJ}},
 {S2(0,8),S2(4,12),EIGHTHS,S1(14),S2(3,9)}, {.95f,.59f,.31f,.39f,.31f}, 46,7,
 B_FM,{0,R,R,7,R,R,R,R,12,R,R,R,0,R,R,7}, 476,1350,.37f,.43f,
 A_BELL,24,S4(0,3,8,13),.102f,
 L_BELL,32,{15,H, 12,R, 19,H, 22,H, 17,H, 14,H, 10,R, 7,H, 12,H, 15,H, 7,H, 10,R, 14,H, 17,H, 22,H, 19,H},.13f,
 .16f,.052f,.625f,.52f,1.0f,.56f,{0,2,1,4,2,0,0,2}},
/* 105 NIGHT TRAIN */
[104] = {162,4,24,-3,1, {{0,MI7},{3,MA7},{-2,SUS},{5,MIN}},
 {S4(0,3,8,14),S2(4,12),EIGHTHS,S1(14),S2(4,10)}, {.95f,.59f,.31f,.39f,.31f}, 47,7,
 B_REESE,{0,R,R,R,7,R,R,R,12,R,R,R,R,0,R,10}, 507,1350,.37f,.43f,
 A_CHIP,24,S4(0,4,8,14),.102f,
 L_SUPER,32,{12,R, 15,H, 10,H, 7,H, 5,H, 8,R, 10,H, 14,H, 15,H, 12,H, 14,R, 10,H, 8,H, 5,H, 7,H, 10,R},.13f,
 .16f,.052f,.50f,.52f,1.0f,.56f,{0,2,1,4,2,0,0,3}},
/* 106 SUTURE */
[105] = {102,4,16,4,1, {{0,MI7},{-4,MA7},{3,SUS},{-2,MAJ}},
 {S2(0,7),S2(4,12),EIGHTHS,S1(14),S2(1,11)}, {.95f,.59f,.31f,.39f,.31f}, 48,7,
 B_PULSE,{0,R,R,R,R,7,R,R,12,R,0,R,R,R,R,7}, 538,1350,.37f,.43f,
 A_PLUCK,24,S4(0,5,8,11),.102f,
 L_SOFT,32,{14,H, 17,H, 19,H, 15,H, 12,R, 7,H, 10,H, 5,H, 17,H, 14,R, 5,H, 10,H, 7,H, 12,H, 15,R, 19,H},.13f,
 .16f,.052f,.75f,.52f,1.0f,.56f,{0,2,1,4,2,0,0,0}},
/* 107 VANISHING POINT */
[106] = {128,4,20,-4,1, {{0,MI7},{3,MA7},{-2,SUS},{5,MIN}},
 {S4(0,4,8,12),S2(4,12),EIGHTHS,S1(14),S2(2,12)}, {.95f,.59f,.31f,.39f,.31f}, 49,7,
 B_ACID,{0,R,R,7,R,R,R,R,12,R,R,0,R,R,R,10}, 569,1350,.37f,.43f,
 A_BELL,24,S4(0,3,8,12),.102f,
 L_SUPER,32,{12,H, 14,H, 19,H, 17,R, 22,H, 19,H, 15,H, 10,H, 14,R, 12,H, 10,H, 15,H, 19,H, 22,R, 17,H, 19,H},.13f,
 .16f,.052f,.375f,.52f,1.0f,.56f,{0,2,1,4,2,0,0,1}},
/* 108 QUARRY · C sharp minor, picks and a slow crane */
[107] = {100,4,16,4,2, {{0,MIN},{-4,MAJ},{5,MIN},{-5,MAJ}},
 {S4(0,6,8,14),S2(4,12),S4(2,6,10,14),S1(15),S4(1,3,9,11)|S1(13)}, {1,.78f,.24f,.28f,.72f}, 39,5.8f,
 B_REESE,{0,H,R,0, R,H,-2,R, 0,H,R,7, H,R,3,2}, 190,950,.36f,.50f,
 A_PLUCK,24,S4(0,3,6,10)|S1(13),.10f,
 L_BELL,32,{12,H,R,12,15,H,H,H, 14,H,H,10,7,H,H,H, 17,H,R,17,20,H,19,H, 15,H,14,H,11,H,H,H},.19f,
 .18f,.05f,.75f,.56f,1.2f,.88f,{0,2,3,4,1,0,2,4}},
/* 109 STARLINGS · B flat minor in six, nobody leads */
[108] = {126,6,14,1,1, {{0,MI7},{-2,MAJ},{5,MI7},{-4,MA7}},
 {S2(0,14),S1(12),EIGHTHS|S4(3,9,15,21),0,S4(5,11,17,23)}, {.88f,.40f,.26f,0,.30f}, 43,6.4f,
 B_SUB,{0,H,H,H,H,H,7,H,H,H,R,0, H,H,H,H,12,H,10,H,7,H,H,R}, 300,0,.50f,.46f,
 A_PLUCK,36,0x00B6DB6Du,.115f,
 L_SOFT,48,{12,H,H,14,15,H,H,H,H,19,H,H, 17,H,H,15,14,H,H,H,H,H,10,H, 17,H,H,19,20,H,H,22,H,H,24,H, 22,H,19,H,H,H,15,H,H,H,H,H},.21f,
 .26f,.05f,1.0f,.62f,1.4f,1.0f,{1,4,2,0,6,0,0,3}},
/* 110 FIVE FINGERS · E minor, a gallop of four and a thumb */
[109] = {106,4,17,-5,1, {{0,MIN},{0,MIN},{-2,MAJ},{1,MAJ}},
 {S2(0,8),S2(4,12),S4(6,7,14,15),0,S4(0,1,2,3)|S4(8,9,10,11)}, {1,1,.24f,0,.85f}, 45,7.2f,
 B_FM,{0,R,R,R, 0,R,R,3, R,R,0,R, 7,R,6,R}, 520,1700,.34f,.48f,
 A_STAB,24,S2(4,12)|S1(15),.09f,
 L_PULSE,32,{R,R,12,13,12,H,R,R, R,R,12,13,16,H,R,R, R,R,19,18,16,H,13,H, 12,H,H,R,7,8,10,11},.13f,
 .10f,.06f,.75f,.40f,.8f,.55f,{0,2,3,0,0,1,4,4}},
/* 111 MIRROR ROOM · F minor, footsteps and what comes back */
[110] = {118,4,18,8,2, {{0,MIN},{3,MA7},{-4,MA7},{-5,MAJ}},
 {S4(0,4,8,12),S1(12),S4(2,6,10,14),S1(7),S4(3,5,9,11)}, {.92f,.85f,.26f,.24f,.42f}, 41,6.8f,
 B_ACID,{0,R,12,R, 0,R,R,10, 0,R,7,R, 3,R,R,2}, 240,1500,.58f,.38f,
 A_BELL,36,S4(0,3,6,9)|S1(12),.12f,
 L_BELL,32,{12,H,H,R,19,H,H,R, 12,H,H,R,20,H,19,H, 15,H,H,R,22,H,H,R, 14,H,H,R,17,H,16,H},.18f,
 .20f,.05f,.75f,.68f,1.6f,.90f,{0,2,1,4,2,2,0,4}},
/* 112 SPILLWAY · D minor, the gates in threes */
[111] = {122,4,16,5,1, {{0,MIN},{-4,MAJ},{3,MAJ},{-2,SUS}},
 {S4(0,3,6,8)|S2(11,14),S2(4,12),ALL16,S2(2,10),S4(1,7,9,15)}, {1,.84f,.30f,.46f,.36f}, 44,7.2f,
 B_REESE,{0,0,R,0, 0,R,0,0, R,0,0,R, 0,0,R,-2}, 230,1700,.36f,.50f,
 A_CHIP,24,S4(0,3,6,9)|S1(12),.08f,
 L_SUPER,32,{19,H,H,H,17,H,15,H, 12,H,H,H,H,H,H,H, 20,H,H,H,19,H,15,H, 17,H,H,H,14,H,10,H},.135f,
 .18f,.065f,.75f,.48f,.9f,.62f,{0,2,1,4,3,0,2,4}},
/* 113 COOLING TOWERS · G minor, one charge a bar */
[112] = {92,4,16,-2,2, {{0,MIN},{1,MAJ},{-4,MAJ},{0,MIN}},
 {S2(0,1)|S1(10),S1(8),S4(2,6,10,14),0,S4(4,7,12,15)}, {1.15f,1,.18f,0,.40f}, 30,2.6f,
 B_SUB,{0,H,H,H, H,H,R,R, 0,H,H,H, 1,H,-2,H}, 220,0,.60f,.60f,
 A_BELL,24,S2(0,8),.10f,
 L_SUPER,32,{12,H,H,H,H,H,H,H, 13,H,H,H,H,H,12,H, 8,H,H,H,H,H,10,H, 7,H,H,H,H,H,H,H},.14f,
 .30f,.045f,1.0f,.56f,1.3f,1.05f,{0,3,1,0,2,0,2,3}},
/* 114 SPINE · C sharp phrygian, something swims */
[113] = {96,4,16,4,2, {{0,MIN},{1,MAJ},{0,MIN},{-2,MIN}},
 {S4(0,3,8,11),S1(12),S4(2,6,10,14),S1(14),S4(5,7,13,15)}, {1,.70f,.22f,.30f,.80f}, 37,5.0f,
 B_REESE,{0,H,H,1, H,H,0,H, H,-2,H,H, 0,H,1,H}, 170,1100,.44f,.52f,
 A_PLUCK,24,S4(0,5,8,13),.10f,
 L_SOFT,32,{12,H,13,12,H,H,H,H, 16,H,13,H,12,H,H,H, 19,H,20,19,H,16,H,H, 17,H,16,H,13,H,12,H},.22f,
 .24f,.045f,.75f,.60f,1.3f,.95f,{0,4,2,4,1,0,3,2}},
/* 115 CHAIROPLANE · A major in three, an organ that opens up */
[114] = {152,3,34,0,2, {{0,MAJ},{5,MAJ},{7,MAJ},{0,MAJ}},
 {S1(0),S2(4,8),S2(2,6)|S1(10),0,S2(4,8)}, {1,.50f,.24f,0,.34f}, 46,8,
 B_PULSE,{0,H,R,R, R,R,R,R, R,R,R,R, 7,H,R,R, R,R,R,R, R,R,R,R}, 420,900,.30f,.48f,
 A_CHIP,24,S2(4,8),.12f,
 L_PULSE,48,{24,H,23,H,24,H, 28,H,H,H,24,H, 21,H,20,H,21,H, 26,H,H,H,21,H, 23,H,22,H,23,H, 26,H,H,H,23,H, 24,H,H,H,19,H, 16,H,19,H,24,H},.14f,
 .16f,.06f,1.0f,.46f,.9f,.62f,{0,4,2,0,8,0,1,2}},
/* 116 CANTILEVER · E flat major, rivets, then a train */
[115] = {116,4,17,6,2, {{0,MAJ},{-3,MIN},{5,MAJ},{7,SUS}},
 {S4(0,4,8,12),S2(4,12),S4(2,6,10,14)|S4(3,7,11,15),S2(6,14),S4(0,3,6,10)|S2(12,13)}, {1,.70f,.28f,.40f,.72f}, 45,7.4f,
 B_FM,{0,R,0,R, 12,R,0,R, 0,R,7,R, 12,R,10,7}, 480,1500,.32f,.46f,
 A_STAB,24,S4(0,3,6,11),.095f,
 L_SUPER,32,{7,H,H,12,H,H,16,H, 14,H,12,H,H,H,H,H, 9,H,H,12,H,H,17,H, 19,H,H,H,H,H,14,H},.14f,
 .20f,.065f,.75f,.50f,1.0f,.68f,{0,4,2,6,0,1,3,4}},
/* 117 HOURGLASS · B minor, seconds */
[116] = {120,4,16,2,2, {{0,MIN},{-4,MA7},{5,MI7},{7,MAJ}},
 {S2(0,8),S1(12),ALL16,0,S4(0,4,8,12)}, {.85f,.55f,.30f,0,.62f}, 40,6,
 B_SUB,{0,H,H,H, H,H,H,R, 0,H,H,H, 7,H,3,H}, 260,0,.52f,.50f,
 A_BELL,36,S4(0,3,6,8)|S2(11,14),.12f,
 L_BELL,64,{24,H,H,H,23,H,H,H, 19,H,H,H,18,H,H,H, 19,H,H,H,16,H,H,H, 14,H,H,H,H,H,H,H, 16,H,H,H,19,H,H,H, 23,H,H,H,21,H,H,H, 18,H,H,H,16,H,H,H, 18,H,H,H,22,H,H,H},.20f,
 .24f,.05f,1.0f,.60f,1.4f,1.0f,{2,4,1,0,0,2,0,1}},
/* 118-132 come from the files in Modules/: only their tempo and length stand here */
[117] = {750.0/7,4,20,0,1},
[118] = {750.0/8,4,16,0,1},
[119] = {140,4,32,0,1},
[120] = {132,4,32,0,1},
[121] = {116,4,32,0,1},
[122] = {126,4,32,0,1},
[123] = {136,4,32,0,1},
[124] = {122,4,32,0,1},
[125] = {84,4,28,0,1},
[126] = {150,4,32,0,1},
[127] = {125,4,24,0,1},
[128] = {750.0/7,4,24,0,1},
[129] = {1500.0/13,4,24,0,1},
[130] = {2250.0/26,4,20,0,1},
[131] = {1500.0/9,4,32,0,1},
/* 133 LAST RASTER: 150, C major, the happy ending every demo deserves */
[132] = {150,4,20,3,1, {{0,MAJ},{-5,MAJ},{-3,MIN},{5,MAJ}},
 {S4(0,4,8,12),S2(4,12),EIGHTHS,S4(2,6,10,14),S2(11,15)}, {1,.8f,.45f,.6f,.25f}, 50,10.0f,
 B_PULSE,{0,R,12,0, R,0,12,R, 0,R,12,0, R,7,12,0}, 260,2200,.34f,.44f,
 A_CHIP,24,ALL16,.085f,
 L_PULSE,64,{16,H,19,H,24,H,19,H, 23,H,H,19,H,H,14,H, 21,H,19,H,16,H,12,H, 17,H,H,16,H,H,14,H,
             16,H,19,H,24,H,26,H, 28,H,H,26,H,H,23,H, 24,H,21,H,16,H,21,H, 21,H,17,H,24,H,23,21}, .15f,
 .10f,.08f,.75f,.45f,.8f,.3f, {0,2,1,2,8,0,0,4}},
};
/* loudness trims, measured */
/* the AHX scenes have no row in the per-scene timbre tables */
#define STUDY(k) ((k) < HX_CHIP ? (k) - HX_STUDIES : (k) - HX_COLOSSAL + HX_CHIP - HX_STUDIES)
static const float kTrim[HX_SCENES] = {
    [0] = 0.94f,
    [1] = 0.93f,
    [2] = 0.65f,
    [3] = 0.94f,
    [4] = 0.93f,
    [5] = 0.97f,
    [6] = 0.86f,
    [7] = 0.79f,
    [8] = 0.85f,
    [9] = 0.92f,
    [10] = 0.61f,
    [11] = 0.87f,
    [12] = 0.84f,
    [13] = 0.81f,
    [14] = 0.88f,
    [15] = 0.77f,
    [16] = 0.86f,
    [17] = 0.88f,
    [18] = 0.83f,
    [19] = 0.95f,
    [20] = 0.62f,
    [21] = 0.86f,
    [22] = 0.83f,
    [23] = 0.75f,
    [24] = 0.85f,
    [25] = 0.80f,
    [26] = 0.90f,
    [27] = 0.66f,
    [28] = 0.91f,
    [29] = 0.90f,
    [30] = 0.85f,
    [31] = 0.88f,
    [32] = 0.94f,
    [33] = 0.74f,
    [34] = 0.80f,
    [35] = 0.94f,
    [36] = 0.91f,
    [37] = 0.78f,
    [38] = 0.78f,
    [39] = 0.89f,
    [40] = 0.86f,
    [41] = 0.94f,
    [42] = 0.62f,
    [43] = 0.65f,
    [44] = 0.85f,
    [45] = 0.87f,
    [46] = 0.80f,
    [47] = 0.93f,
    [48] = 0.71f,
    [49] = 0.65f,
    [50] = 0.74f,
    [51] = 0.89f,
    [52] = 0.86f,
    [53] = 0.81f,
    [54] = 0.96f,
    [55] = 0.84f,
    [56] = 0.79f,
    [57] = 0.94f,
    [58] = 0.98f,
    [59] = 0.77f,
    [60] = 0.78f,
    [61] = 0.58f,
    [62] = 0.74f,
    [63] = 0.63f,
    [64] = 0.87f,
    [65] = 0.68f,
    [66] = 0.79f,
    [67] = 0.71f,
    [68] = 0.81f,
    [69] = 0.93f,
    [70] = 0.69f,
    [71] = 1.00f,
    [72] = 0.92f,
    [73] = 0.86f,
    [74] = 0.88f,
    [75] = 1.02f,
    [76] = 1.06f,
    [77] = 0.84f,
    [78] = 1.21f,
    [79] = 0.66f,
    [80] = 0.76f,
    [81] = 0.62f,
    [82] = 0.77f,
    [83] = 0.62f,
    [84] = 0.60f,
    [85] = 0.65f,
    [86] = 0.73f,
    [87] = 0.69f,
    [88] = 0.80f,
    [89] = 0.62f,
    [90] = 0.62f,
    [91] = 0.62f,
    [92] = 0.85f,
    [93] = 0.68f,
    [94] = 0.74f,
    [95] = 0.62f,
    [96] = 0.67f,
    [97] = .78f,
    [98] = .81f,
    [99] = .68f,
    [100] = .79f,
    [101] = .69f,
    [102] = .83f,
    [103] = .73f,
    [104] = .79f,
    [105] = .76f,
    [106] = .78f,
    [107] = 0.69f,
    [108] = 0.60f,
    [109] = 1.10f,
    [110] = 0.64f,
    [111] = 0.70f,
    [112] = 0.64f,
    [113] = 0.55f,
    [114] = 0.90f,
    [115] = 0.78f,
    [116] = 0.56f,
    [117] = 0.97f,
    [118] = 1.00f,
    [119] = 1.00f,
    [120] = 1.03f,
    [121] = 0.97f,
    [122] = 1.01f,
    [123] = 1.04f,
    [124] = 0.96f,
    [125] = 1.05f,
    [126] = 1.03f,
    [127] = 0.95f,
    [128] = 1.00f,
    [129] = 0.97f,
    [130] = 0.90f,
    [131] = 0.95f,
    [132] = 0.84f,
};

static double SR = 48000.0;
static _Atomic int64_t g_pos = 0, g_seek = -1;
static _Atomic int g_paused = 0;
static _Atomic float g_gain = 0.85f;

const unsigned char hx_show[HX_SHOW] = {0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, 32, 33, 34, 35, 36, 37, 38, 39, 40, 41, 42, 43, 44, 45, 46, 47, 48, 49, 50, 51, 52, 53, 54, 55, 56, 57, 58, 59, 60, 61, 62, 63, 64, 65, 66, 67, 68, 69, 70, 71, 72, 73, 74, 75, 76, 77, 78, 79, 80, 81, 82, 83, 84, 85, 86, 87, 88, 89, 90, 91, 92, 93, 94, 95, 96, 97, 98, 99, 100, 101, 102, 103, 104, 105, 106, 107, 108, 109, 110, 111, 112, 113, 114, 115, 116, 117, 118, 119, 120, 121, 122, 123, 124, 125, 126, 127, 128, 129, 130, 131, 132};
int hx_slot(int id) { for (int i = 0; i < HX_SHOW; i++) if (hx_show[i] == id) return i; return -1; }
int hx_number(int slot) { return hx_show[slot] + 1; }
int hx_find(int number) { for (int i = 0; i < HX_SHOW; i++) if (hx_number(i) == number) return i; return -1; }

static double tune_seconds(const Tune *s) {
    int i = (int)(s - T) - HX_TRACKS;
    if (i >= 0 && mod_is_external(i) && mod_track(i)) return mod_track(i)->seconds;
    return s->bars * s->beats * 60.0 / s->bpm; }
double hx_scene_start(int k) {
    double t = 0;
    for (int i = 0; i < k && i < HX_SHOW; i++) t += tune_seconds(&T[hx_show[i]]);
    return t;
}
double hx_length(void) { return hx_scene_start(HX_SHOW); }

static int locate(double t, double *in) {
    int k = 0;
    double start = 0;
    while (k < HX_SHOW - 1 && t >= start + tune_seconds(&T[hx_show[k]])) start += tune_seconds(&T[hx_show[k++]]);
    *in = t - start;
    return hx_show[k];
}
/* the last two beats drop out before the cut */
static int in_break(const Tune *s, double beat) { return beat >= s->bars * s->beats - 2.0; }

/* The same pattern changes drive audio, history and picture. Evaluate the
   bar of each candidate hit, including when its decay crosses a bar line. */
static uint32_t phrase_mask(const Tune *s, uint32_t mask, int part, int bar) {
    if (s < T + HX_STUDIES || s == T + HX_SCENES - 1) return mask;
    if (part == KICK && s == T + HX_STUDIES) {
        const uint32_t gaps[] = {S2(0,12), S2(4,16), S2(0,8)|S1(16), S2(4,12)};
        return gaps[(bar / 4) & 3];
    }
    if (bar == s->bars - 5 && (part == KICK || part == HAT)) return 0;
    if (part == SNARE && (bar & 7) == 7) mask |= S2(s->beats * 4 - 3, s->beats * 4 - 1);
    return mask;
}

/* beats since `mask` last fired, or 1e9 */
static double since(const Tune *s, uint32_t mask, int part, double beat) {
    if (!mask) return 1e9;
    int spb = s->beats * 4, n = (int)floor(beat * 4.0), first = s->enter[part] * spb;
    for (int i = n; i >= first && i > n - 33 && i >= 0; i--)
        if ((phrase_mask(s, mask, part, i / spb) >> (i % spb)) & 1u && !in_break(s, i * 0.25)) return beat - i * 0.25;
    return 1e9;
}
static double bass_note(const Tune *s, double beat, int *note) {
    int spb = s->beats * 4, i = (int)floor(beat * 4.0), first = s->enter[5] * spb;
    *note = R;
    if (i < first || in_break(s, beat)) return 1e9;
    while (i > first && s->bassPat[i % spb] == H) i--;
    *note = s->bassPat[i % spb];
    return *note <= R ? 1e9 : beat - i * 0.25;
}
static double lead_note(const Tune *s, double beat, int *note) {
    int i = (int)floor(beat * 2.0), first = s->enter[7] * s->beats * 2;
    *note = R;
    if (s->lead == L_NONE || i < first || beat >= s->bars * s->beats - 0.5) return 1e9;
    while (i > first && s->leadPat[i % s->leadLen] == H) i--;
    *note = s->leadPat[i % s->leadLen];
    return *note <= R ? 1e9 : beat - i * 0.5;
}

static void sync_at(int k, double in, HXSync *o) {
    const Tune *s = &T[k];
    double spb = 60.0 / s->bpm, b = in / spb, total = tune_seconds(s);
    memset(o, 0, sizeof *o);
    o->beat = (float)b;
    o->bpm = (float)s->bpm;
    o->kick = (float)exp(-since(s, s->drum[KICK], KICK, b) * spb * 9.0) * fminf(s->drumLv[KICK] * 1.1f, 1.0f);
    o->snare = (float)exp(-since(s, s->drum[SNARE], SNARE, b) * spb * 11.0);
    o->hat = (float)fmax(exp(-since(s, s->drum[HAT], HAT, b) * spb * 28.0) * 0.5, exp(-since(s, s->drum[OPEN], OPEN, b) * spb * 12.0));
    o->arp = (float)exp(-since(s, s->arpMask, 6, b) * spb * 9.0);
    int n;
    o->bass = (float)exp(-bass_note(s, b, &n) * spb * 5.0);
    double a = lead_note(s, b, &n);
    o->lead = (float)exp(-a * spb * 3.0);
    int ln = n > R ? n : 12;
    o->note = (float)fmin(fmax(ln / 24.0, 0.0), 1.0);
    const Module *m = k >= HX_CHIP && k < HX_COLOSSAL ? mod_get(k - HX_CHIP) : 0;
    if (m) {                                                  /* the picture hears the module's own pattern data */
        int note = 0;
        o->kick = (float)exp(-mod_since(m, in, MI_KICK, MI_KICK, 0) * 9.0);
        o->snare = (float)exp(-mod_since(m, in, MI_SNARE, MI_SNARE, 0) * 11.0);
        o->hat = (float)fmax(exp(-mod_since(m, in, MI_HAT, MI_HAT, 0) * 28.0) * 0.5, exp(-mod_since(m, in, MI_OPEN, MI_OPEN, 0) * 12.0));
        o->bass = (float)exp(-mod_since(m, in, MI_BASS, MI_BASS, 0) * 5.0);
        o->arp = (float)exp(-mod_since(m, in, MI_ARP, MI_ARP3, 0) * 9.0);
        o->lead = (float)exp(-mod_since(m, in, MI_LEAD, MI_LEAD2, &note) * 3.0);
        o->note = (float)fmin(fmax((note - 24) / 24.0, 0.0), 1.0);
    }
    const Track *tr = k >= HX_TRACKS && k < HX_TRACKS + MOD_TRACKS ? mod_track(k - HX_TRACKS) : 0;
    if (tr) {                                                 /* any tracker file: beats are rows / 4, whatever its tempo does */
        int note = 0;
        b = tr_rows(tr, in) / 4.0; o->beat = (float)b;
        if (mod_is_external(k - HX_TRACKS)) o->bpm = (float)fmax((tr_rows(tr, in + 0.5) - tr_rows(tr, in - 0.5)) * 15.0, 20.0);
        o->kick = (float)exp(-tr_since(tr, in, TR_KICK, 0) * 9.0);
        o->snare = (float)exp(-tr_since(tr, in, TR_SNARE, 0) * 11.0);
        o->hat = (float)fmax(exp(-tr_since(tr, in, TR_HAT, 0) * 28.0) * 0.5, exp(-tr_since(tr, in, TR_OPEN, 0) * 12.0));
        o->bass = (float)exp(-tr_since(tr, in, TR_BASS, 0) * 5.0);
        o->arp = (float)exp(-tr_since(tr, in, TR_CHORD, 0) * 9.0);
        o->lead = (float)exp(-tr_since(tr, in, TR_LEAD, &note) * 3.0);
        o->note = (float)fmin(fmax((note - 55) / 30.0, 0.0), 1.0);
    }
    int bar = (int)(b / s->beats);
    o->bar = (float)bar;
    o->chord = (float)((bar / s->chordBars) & 3);
    o->chordBeats = (float)(b - (bar / s->chordBars) * s->chordBars * s->beats);
    o->phase = (float)(in / total);
    o->scene = (float)k;
    o->sceneTime = (float)in;
    double left = total - in, c = 0;
    if (left < 0.28) c = 1.0 - left / 0.28;
    if (in < 0.28) c = 1.0 - in / 0.28;
    o->trans = (float)(c * c * (3.0 - 2.0 * c));
}

static int scene_time(double t, double *in) {
    double length = hx_length();
    t = fmod(t, length);
    return locate(t < 0 ? t + length : t, in);
}

void hx_sync(double t, HXSync *o) {
    double in;
    int k = scene_time(t, &in);
    sync_at(k, in, o);
}

void hx_history(double t, float *out) {
    double in;
    int k = scene_time(t, &in);
    for (int i = 0; i < HX_HIST; i++) {
        HXSync y; double ago = i / HX_HIST_RATE;
        memset(&y, 0, sizeof y);
        if (ago <= in) sync_at(k, in - ago, &y);
        out[i * 4] = y.kick; out[i * 4 + 1] = y.snare; out[i * 4 + 2] = y.lead; out[i * 4 + 3] = y.hat;
    }
}

/* ---------------------------------------------------------------- audio */

static const int kComb[4] = {1557, 1617, 1491, 1422}, kAll[2] = {556, 441};
static struct {
    double bass, bass2, sub, mod, arp, arpM, lead[5], leadM, pad[4], stab[4];
    float lp, bp, plp[4], hp, vlp, leadHz, bassHz, gain, trim, slp; int chip;
    float eL[ECHO], eR[ECHO], cb[2][4][2048], cs[2][4], ap[2][2][1024];
    uint32_t w, rng;
} S;

void hx_start(double sr) { mod_load(); SR = sr; memset(&S, 0, sizeof S); S.rng = 0x1234567u; S.leadHz = 440; S.bassHz = 55; S.trim = 1; }
void hx_seek(double t) { atomic_store(&g_seek, (int64_t)(t * SR)); atomic_store(&g_pos, (int64_t)(t * SR)); }
void hx_set_paused(int p) { atomic_store(&g_paused, p); }
void hx_set_gain(float g) { atomic_store(&g_gain, g); }
double hx_position(void) { return (double)atomic_load(&g_pos) / SR; }

static inline float noise(void) { S.rng ^= S.rng << 13; S.rng ^= S.rng >> 17; S.rng ^= S.rng << 5; return (float)(int32_t)S.rng * 4.6566e-10f; }
static inline double hz(double semi) { return 55.0 * exp2(semi / 12.0); }
static inline double adv(double *p, double f) { *p += f / SR; if (*p >= 1.0) *p -= floor(*p); return *p; }
static inline double blep(double t, double dt) {
    if (t < dt) { t /= dt; return t + t - t * t - 1.0; }
    if (t > 1.0 - dt) { t = (t - 1.0) / dt; return t * t + t + t + 1.0; }
    return 0.0;
}
static inline double saw(double p, double f) { return 2.0 * p - 1.0 - blep(p, f / SR); }
static inline double pulse(double p, double w, double f) {
    double q = p - w; if (q < 0) q += 1.0;
    return (p < w ? 1.0 : -1.0) + blep(p, f / SR) - blep(q, f / SR) - (2.0 * w - 1.0);
}
static inline double gate(double sec, double atk) { return 1.0 - exp(-sec / atk); }

static float room(int ch, float x) {
    float y = 0;
    for (int i = 0; i < 4; i++) {
        int len = kComb[i] + ch * 23; uint32_t p = S.w % (uint32_t)len;
        float d = S.cb[ch][i][p];
        S.cs[ch][i] += 0.72f * (d - S.cs[ch][i]);
        S.cb[ch][i][p] = x + S.cs[ch][i] * 0.86f;
        y += d;
    }
    for (int i = 0; i < 2; i++) {
        int len = kAll[i] + ch * 23; uint32_t p = S.w % (uint32_t)len;
        float d = S.ap[ch][i][p], v = y + d * 0.5f;
        S.ap[ch][i][p] = v; y = d - v * 0.5f;
    }
    return y * 0.25f;
}

void hx_render(int frames, float *Lo, float *Ro) {
    int64_t sk = atomic_exchange(&g_seek, (int64_t)-1), pos = atomic_load(&g_pos);
    if (sk >= 0) {
        pos = sk;
        memset(S.eL, 0, sizeof S.eL); memset(S.eR, 0, sizeof S.eR); memset(S.cb, 0, sizeof S.cb); memset(S.ap, 0, sizeof S.ap);
    }
    if (atomic_load(&g_paused)) {
        memset(Lo, 0, sizeof(float) * (size_t)frames); memset(Ro, 0, sizeof(float) * (size_t)frames);
        return;
    }
    int64_t total = (int64_t)(hx_length() * SR);
    float target = atomic_load(&g_gain);
    double nyq = SR * 0.12;

    // Locate once per block. Rebase on score boundaries without accumulating drift.
    int slot = 0;
    double start = 0, end = tune_seconds(&T[hx_show[0]]);
    for (int n = 0; n < frames; n++) {
        if (pos >= total) { pos %= total; slot = 0; start = 0; end = tune_seconds(&T[hx_show[0]]); }
        double now = (double)pos / SR;
        while (now >= end && slot < HX_SHOW - 1) {
            start = end;
            end += tune_seconds(&T[hx_show[++slot]]);
        }
        int k = hx_show[slot];
        double in = now - start;
        const Tune *s = &T[k];
        if ((k >= HX_CHIP && k < HX_COLOSSAL) || (k >= HX_TRACKS && k < HX_TRACKS + MOD_TRACKS)) {   /* four voices of AHX and nothing else: no reverb, no echo */
            if (S.chip != k) {
                S.chip = k;
                memset(S.eL, 0, sizeof S.eL); memset(S.eR, 0, sizeof S.eR); memset(S.cb, 0, sizeof S.cb); memset(S.ap, 0, sizeof S.ap);
            }
            const Module *m = k < HX_TRACKS ? mod_get(k - HX_CHIP) : 0; const Track *y = k < HX_TRACKS ? 0 : mod_track(k - HX_TRACKS);
            const int16_t *pcm = m ? m->pcm : y ? y->pcm : 0; int64_t frames = m ? m->frames : y ? y->len : 0;
            float l = 0, rr = 0;
            double at = in * MOD_RATE; int64_t i0 = (int64_t)at;
            if (pcm && i0 >= 0 && i0 + 1 < frames) {
                const int16_t *p = pcm + i0 * 2; float f = (float)(at - (double)i0), g = kTrim[k] / 32768.0f;
                g *= (float)fmin(fmin(in, frames / (double)MOD_RATE - in) * 200.0, 1.0);
                l = (p[0] + (p[2] - p[0]) * f) * g; rr = (p[1] + (p[3] - p[1]) * f) * g;
            }
            S.gain += (target - S.gain) * 0.0005f;
            Lo[n] = l * S.gain; Ro[n] = rr * S.gain; pos++;
            continue;
        }
        S.chip = 0;
        double spb = 60.0 / s->bpm, b = in / spb, t = in;
        int bar = (int)(b / s->beats), spbar = s->beats * 4;
        const int *ch = s->prog[(bar / s->chordBars) & 3], *iv = kChord[ch[1]];
        double root = s->key + ch[0], q;
        float drums = 0, music = 0, wet = 0, verb = 0, padL = 0, padR = 0;
        double duck = 1.0;

        if ((q = since(s, s->drum[KICK], KICK, b) * spb) < 1.0) {
            double ph = s->kickHz * q + 160.0 * (1.0 - exp(-q * 34.0)) / 34.0;
            drums += (float)(sin(TAU * ph) * exp(-q * s->kickDecay)) * s->drumLv[KICK] * 0.95f + noise() * (float)exp(-q * 450.0) * 0.22f;
            duck = 1.0 - 0.62 * s->drumLv[KICK] * exp(-q * 9.0);
        }
        if ((q = since(s, s->drum[SNARE], SNARE, b) * spb) < 0.6) {
            float v = (noise() * (float)exp(-q * 18.0) * 0.36f + (float)(sin(TAU * (185.0 * q + 2.0 * (1.0 - exp(-q * 40.0)))) * exp(-q * 24.0)) * 0.32f) * s->drumLv[SNARE];
            drums += v; verb += v * 0.35f;
        }
        float nz = noise(), hpn = nz - S.hp; S.hp = nz;
        if ((q = since(s, s->drum[HAT], HAT, b) * spb) < 0.2) {
            int st = (int)floor(b * 4.0) & 3;
            drums += hpn * (float)exp(-q * 80.0) * 0.13f * s->drumLv[HAT] * (st == 0 ? 1.0f : st == 2 ? 0.8f : 0.5f);
        }
        if ((q = since(s, s->drum[OPEN], OPEN, b) * spb) < 0.4) drums += hpn * (float)exp(-q * 16.0) * 0.10f * s->drumLv[OPEN];
        if ((q = since(s, s->drum[PERC], PERC, b) * spb) < 0.5) {   /* struck metal / wood */
            static const float strike[HX_CHIP-HX_STUDIES+HX_TRACKS-HX_COLOSSAL] = {311, 990, 466, 771, 1230, 587, 370, 880, 233, 659,
                                                                  440, 698, 587, 523, 784, 494, 659, 1047, 622, 740,
                                                                  294, 196, 185, 659, 880, 175, 392, 494, 466, 587,
                                                                  294, 659, 247, 523, 784, 175, 440, 139,
                                                                  370, 440, 294, 784, 659, 494, 880, 523, 165, 587,
        293, 207, 932, 622, 196, 740, 554, 330, 494, 698,
        1108, 932, 220, 698, 330, 98, 147, 880, 1245, 1480};
            double f = k >= HX_STUDIES && k < HX_SCENES-1 ? strike[STUDY(k)] :
                       k == 1 || k == 14 ? 411.0 : k == 7 ? 830.0 : 620.0;
            float v = (float)(sin(TAU * f * q) * sin(TAU * f * 1.483 * q + 1.0) * exp(-q * (k == 1 || k == 14 ? 16.0 : 38.0))) * 0.42f * s->drumLv[PERC];
            drums += v; verb += v * 0.6f;
        }
        /* riser and snare roll into the cut */
        double left = s->bars * s->beats - b;
        if (left < 2.0) {
            double r = 1.0 - left / 2.0, rq = fmod(b * 4.0, 1.0) * spb * 0.25;
            float v = hpn * (float)(r * r) * 0.10f + noise() * (float)(exp(-rq * 30.0) * r) * 0.16f;
            drums += v * (s->drum[SNARE] ? 1.0f : 0.25f); verb += v * 0.4f;
        }

        /* bass */
        {
            int bn; double age = bass_note(s, b, &bn), sec = age * spb;
            float env = 0;
            if (bn > R) {
                double f = hz(root + bn);
                S.bassHz += (float)((f - S.bassHz) * (s->bass == B_ACID ? 0.0012 : s->bass == B_SUB ? 0.004 : 0.05));
                env = (float)(gate(sec, 0.003));
                if (s->bass != B_SUB && s->bass != B_REESE) env *= (float)exp(-sec * (s->bass == B_FM ? 9.0 : 6.0));
                if (s->bass == B_SUB) env *= (float)exp(-sec * 0.8);
            }
            S.vlp += (env - S.vlp) * 0.006f;      /* click-free amplitude */
            double f = S.bassHz, v = 0;
            float amp = S.vlp;
            int st = (int)floor(b * 4.0) % spbar;
            double sweep = 0.5 - 0.5 * cos(TAU * b / (s->bars * s->beats)), accent = 1.0;
            switch (s->bass) {
                case B_FM: v = sin(TAU * adv(&S.bass, f) + (1.2 + 3.0 * exp(-sec * 14.0)) * sin(TAU * adv(&S.mod, f * 1.5))); break;
                case B_SUB: v = sin(TAU * adv(&S.bass, f)); v += 0.25 * sin(2 * TAU * S.bass) + 0.1 * v * v * v; break;
                case B_REESE: v = 0.55 * (saw(adv(&S.bass, f * 1.006), f) + saw(adv(&S.bass2, f * 0.994), f)); break;
                case B_ACID: v = saw(adv(&S.bass, f), f); accent = (0x9254u >> st) & 1 ? 1.7 : 0.8; break;
                default: v = 0.55 * saw(adv(&S.bass, f), f) + 0.45 * pulse(S.bass, 0.5 + 0.33 * sin(t * 1.3), f);
            }
            double cut = s->cut + s->cutEnv * (0.25 + 0.75 * sweep) * accent * exp(-fmin(sec, 9.0) * (s->bass == B_ACID ? 9.0 : 7.0));
            if (s->bass == B_REESE) cut = s->cut + s->cutEnv * (0.5 + 0.5 * sin(TAU * b / 8.0));
            if (s->bass == B_SUB) cut = 900.0;
            float fc = (float)(2.0 * sin(3.14159265 * fmin(cut, nyq) / SR));
            S.lp += fc * S.bp; float hp = (float)v - S.lp - s->res * 2.0f * S.bp; S.bp += fc * hp;
            float o = tanhf(S.lp * 1.2f) * amp * s->bassLv;
            if (s->bass != B_SUB) o += (float)sin(TAU * adv(&S.sub, hz(root))) * 0.20f * amp;
            music += o;
        }
        /* arpeggio / stabs */
        if (s->arp && (q = since(s, s->arpMask, 6, b) * spb) < 2.5) {
            int idx = (int)floor((b * 4.0) - q / spb * 4.0 + 0.01);
            double v = 0;
            if (s->arp == A_CHIP) {                       /* one chord note per PAL frame */
                double f = hz(root + s->arpOct + iv[(int)(t * 50.0) & 3]);
                v = pulse(adv(&S.arp, f), 0.5 + 0.40 * sin(t * 0.9), f) * exp(-q * 7.0) * gate(q, 0.002);
            } else if (s->arp == A_STAB) {
                for (int i = 0; i < 4; i++) { double f = hz(root + s->arpOct + iv[i]); v += saw(adv(&S.stab[i], f), f); }
                S.slp += (float)(0.03 + 0.18 * exp(-q * 14.0)) * ((float)v - S.slp);
                v = S.slp * exp(-q * 9.0) * gate(q, 0.003);
            } else {
                static const int order[8] = {0, 2, 1, 3, 2, 1, 3, 2};
                double f = hz(root + s->arpOct + iv[order[idx & 7]] + ((idx >> 3) & 1 ? 12 : 0));
                if (s->arp == A_BELL) v = sin(TAU * f * q + 2.4 * exp(-q * 9.0) * sin(TAU * f * 3.5 * q)) * exp(-q * 3.8) * gate(q, 0.001);
                else v = saw(adv(&S.arp, f), f) * exp(-q * 14.0) * gate(q, 0.001) * 1.2;
            }
            float o = (float)v * s->arpLv;
            music += o; wet += o * s->wet; verb += o * 0.7f;
        }
        float side = 0;
        /* lead */
        {
            int nt; double a = lead_note(s, b, &nt), sec = a * spb;
            if (nt > R) {
                double tgt = hz(24.0 + s->key + nt), vib = 1.0 + 0.0065 * sin(t * 33.0) * fmin(sec * 2.0, 1.0);
                S.leadHz += (float)((tgt - S.leadHz) * (s->lead == L_SOFT ? 0.0012 : 0.004));
                double f = S.leadHz * vib, v = 0;
                switch (s->lead) {
                    case L_PULSE: v = pulse(adv(&S.lead[0], f), 0.30 + 0.18 * sin(t * 2.1), f) * exp(-sec * 1.4); break;
                    case L_BELL: v = sin(TAU * tgt * sec + 2.0 * exp(-sec * 5.0) * sin(TAU * tgt * 2.0 * sec)) * exp(-sec * 2.0) * 1.2; break;
                    case L_SOFT: v = (sin(TAU * adv(&S.lead[0], f)) + 0.18 * sin(2 * TAU * S.lead[0]) + 0.02 * noise()) * exp(-sec * 0.5) * gate(sec, 0.05); break;
                    default:
                        for (int i = 0; i < 5; i++) { double g = f * (1.0 + 0.0045 * (i - 2)); v += saw(adv(&S.lead[i], g), g); }
                        v *= 0.42 * exp(-sec * 1.6);
                }
                if (k >= HX_STUDIES && k < HX_SCENES - 1) {
                    // Each study has a distinct overtone and stereo answer.
                    // In the middle phrase it steps out from behind the melody.
                    static const float ratios[HX_CHIP-HX_STUDIES+HX_TRACKS-HX_COLOSSAL] = {2.76f, 2, 1.5f, 3, 4, 2.01f, 1.498f, 3.01f, 2.41f, 2.5f,
                                                                       2, 3, 2, 4, 3.01f, 2, 3, 4, 2.01f, 2,
                                                                       2, 2, 3, 2, 3.01f, 2, 2.01f, 4, 3, 2,
                                                                       2, 2, 2.01f, 3, 3, 2.76f, 2, 1.5f,
                                                                       3, 2, 1.5f, 3, 2.01f, 4, 2, 2, 2.01f, 2,
        2.41f, 3, 1.5f, 4, 2.01f, 3.01f, 2.76f, 2, 1.498f, 2.5f,
        2.76f, 2, 3.01f, 4, 1.5f, 2, 2.01f, 3, 1.5f, 2.76f};
                    double partial = ratios[STUDY(k)];
                    double phase = TAU * adv(&S.leadM, tgt * partial);
                    double arc = sin(0.5 * TAU * b / (s->bars * s->beats));
                    double bell = sin(phase + 0.38 * sin(phase * 0.5)) * exp(-sec * 4);
                    v += (0.1 + 0.38 * arc * arc) * bell;
                    side = (float)(0.23 * s->leadLv * gate(sec, .008) * bell * sin(TAU * b / (s->beats * 2)));
                }
                float o = (float)(v * gate(sec, 0.003)) * s->leadLv;
                music += o; wet += o * s->wet; verb += o * 0.8f;
            }
        }
        /* pad, two poles per side */
        {
            double len = s->beats * s->chordBars, bb = fmod(b, len), env = fmin(bb * 1.5, 1.0) * fmin((len - bb) * 4.0, 1.0);
            for (int i = 0; i < 4; i++) {
                double f = hz(root + 12 + iv[i]) * (1.0 + 0.0024 * (i - 1.5));
                float v = (float)(saw(adv(&S.pad[i], f), f) * env);
                if (i & 1) padL += v; else padR += v;
            }
            float c = s->padCut * (float)(1.2 + 0.6 * sin(t * 0.5));
            S.plp[0] += c * (padL - S.plp[0]); S.plp[1] += c * (padR - S.plp[1]);
            S.plp[2] += c * 2 * (S.plp[0] - S.plp[2]); S.plp[3] += c * 2 * (S.plp[1] - S.plp[3]);
            padL = S.plp[2] * s->pad * 1.4f; padR = S.plp[3] * s->pad * 1.4f;
        }
        uint32_t w = S.w & (ECHO - 1), ed = (uint32_t)(spb * s->echoBeats * SR);
        if (ed > ECHO - 1) ed = ECHO - 1;
        uint32_t r = (w - ed) & (ECHO - 1);
        float dl = S.eL[r], dr = S.eR[r];
        S.eL[w] = wet + dr * s->echoFb; S.eR[w] = dl * s->echoFb;
        float vl = room(0, verb + padL * 0.5f + dl * 0.3f) * s->verb, vr = room(1, verb + padR * 0.5f + dr * 0.3f) * s->verb;
        S.w++;
        float d = (float)duck;
        S.trim += (kTrim[k] - S.trim) * 0.001f;
        float l = drums + (music + side + padL + dl * 0.8f + vl) * d, rr = drums + (music - side + padR + dr * 0.8f + vr) * d;
        S.gain += (target - S.gain) * 0.0005f;
        Lo[n] = tanhf(l * S.trim) * S.gain; Ro[n] = tanhf(rr * S.trim) * S.gain;
        pos++;
    }
    if (atomic_load(&g_seek) < 0) atomic_store(&g_pos, pos);   /* a seek made meanwhile wins */
}
