#include "polygons.h"
#include "clipper2/clipper.engine.h"
#include "clipper2/clipper.offset.h"

using namespace Clipper2Lib;

namespace {
constexpr double scale = 4096;
Paths64 input[2], output;
Path64 ring[2];
}

extern "C" {

void poly_clear(void) {
    for (int i = 0; i < 2; i++) { input[i].clear(); ring[i].clear(); }
    output.clear();
}

void poly_point(int32_t side, double x, double y) { ring[side].emplace_back(x * scale, y * scale); }

void poly_ring(int32_t side) {
    if (!ring[side].empty()) input[side].push_back(ring[side]);
    ring[side].clear();
}

void poly_clip(int32_t operation) {
    Clipper64 clipper;
    clipper.PreserveCollinear(false);
    clipper.AddSubject(input[0]);
    clipper.AddClip(input[1]);
    clipper.Execute(static_cast<ClipType>(operation), FillRule::NonZero, output);
}

void poly_stroke(int32_t side, double width, int32_t isRound) {
    ClipperOffset offset(2, 0.02 * scale);
    for (auto &path : input[side]) {
        // A ring that ends where it began is closed.
        bool closed = path.size() > 2 && path.front() == path.back();
        if (closed) path.pop_back();
        offset.AddPath(path, JoinType::Round, closed ? EndType::Joined : isRound ? EndType::Round : EndType::Butt);
    }
    Paths64 result;
    offset.Execute(width / 2 * scale, result);
    input[side] = result;
}

int32_t poly_rings(void) { return static_cast<int32_t>(output.size()); }
int32_t poly_count(int32_t i) { return static_cast<int32_t>(output[i].size()); }
double poly_x(int32_t r, int32_t i) { return output[r][i].x / scale; }
double poly_y(int32_t r, int32_t i) { return output[r][i].y / scale; }

}
