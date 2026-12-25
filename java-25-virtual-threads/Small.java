// A whole program: no class, no "public static void main", java.util imported for you.
void main() {
    record Point(int x, int y) {}
    var points = new Object[2_000_000];
    for (int i = 0; i < points.length; i++) points[i] = new Point(i, i);
    System.gc();
    var rt = Runtime.getRuntime();
    IO.println((rt.totalMemory() - rt.freeMemory()) / 1_000_000 + " MB for two million small objects");
    java.lang.ref.Reference.reachabilityFence(points);
}
