/// Distance in logical pixels along either axis at which a press becomes a drag.
const double dragThreshold = 3;

bool isDrag(double dx, double dy) =>
    dx.abs() >= dragThreshold || dy.abs() >= dragThreshold;
