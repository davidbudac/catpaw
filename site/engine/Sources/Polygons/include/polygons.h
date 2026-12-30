#pragma once
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif

/// Adds a point to the ring being built, `side` 0 for the subject and 1 for what is cut from it.
void poly_point(int32_t side, double x, double y);
/// Ends the ring.
void poly_ring(int32_t side);
/// 1 is intersection, 2 union, 3 difference.
void poly_clip(int32_t operation);
/// Turns the subject's lines into what a pen of this width would draw.
void poly_stroke(int32_t side, double width, int32_t isRound);
/// The result, one ring after the other.
int32_t poly_rings(void);
int32_t poly_count(int32_t ring);
double poly_x(int32_t ring, int32_t i);
double poly_y(int32_t ring, int32_t i);
void poly_clear(void);

#ifdef __cplusplus
}
#endif
