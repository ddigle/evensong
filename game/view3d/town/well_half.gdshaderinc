#ifndef TOWN_WELL_HALF
#define TOWN_WELL_HALF
const float ROW[12] = {-28.708, -17.410, -7.181, 0.000, 5.475, 10.485, 14.744, 19.375, 25.526, 32.175, 39.403, 44.084};
const float HALF[12] = {16.575, 16.932, 17.442, 17.952, 18.462, 19.278, 20.400, 21.930, 23.970, 26.265, 28.815, 30.345};
float half_at(float y) { for (int i = 1; i < 12; i++) { if (y < ROW[i]) { return mix(HALF[i - 1], HALF[i], clamp((y - ROW[i - 1]) / (ROW[i] - ROW[i - 1]), 0.0, 1.0)); } } return HALF[11]; }
#endif
