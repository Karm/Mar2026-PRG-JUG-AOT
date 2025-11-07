package biz.karms;

import java.util.ArrayList;
import java.util.Collections;
import java.util.List;

public class Main {
    private static int WIDTH = 100;
    private static int HEIGHT = 30;

    // ANSI control sequences
    private static final String CSI = "\033[";
    private static final String CLEAR_SCREEN = CSI + "2J";
    private static final String HIDE_CURSOR = CSI + "?25l";
    private static final String SHOW_CURSOR = CSI + "?25h";
    private static final String COLOR_BRIGHT_BLUE = CSI + "94m";
    private static final String COLOR_RESET = CSI + "0m";
    private static final char[] FADE_CHARS = { ' ', '░', '▒', '▓', '█' };
    private static final String[] LOGO_TEMPLATE = {
            "████████  ███████████   ███           ███",
            "  ████    ████    ████  ████         ████",
            "  ████    ████    ████  █████       █████",
            "  ████    ███████████   ██████     ██████",
            "  ████    ███████████   ███ ███   ███ ███",
            "  ████    ████    ████  ███  ███ ███  ███",
            "  ████    ████    ████  ███   █████   ███",
            "████████  ███████████   ███    ███    ███"
    };

    static class Point {
        int x, y;

        Point(int x, int y) {
            this.x = x;
            this.y = y;
        }
    }

    public static void main(String[] args) throws InterruptedException {
        // ./Floppy <width> <height>
        if (args.length >= 1) {
            try {
                WIDTH = Integer.parseInt(args[0]);
            } catch (NumberFormatException ignored) {
            }
        }
        if (args.length >= 2) {
            try {
                HEIGHT = Integer.parseInt(args[1]);
            } catch (NumberFormatException ignored) {
            }
        }
        // reset back to sane colours
        Runtime.getRuntime().addShutdownHook(new Thread(() -> {
            System.out.print(SHOW_CURSOR + COLOR_RESET);
            System.out.flush();
        }));
        System.out.print(CLEAR_SCREEN + HIDE_CURSOR + COLOR_BRIGHT_BLUE);
        System.out.flush();
        final int[][] state = new int[HEIGHT][WIDTH];
        final List<Point> allPoints = new ArrayList<>();
        final int scaleX = 2;
        final int logoWidth = LOGO_TEMPLATE[0].length() * scaleX;
        final int logoHeight = 15;
        final int offsetX = Math.max(0, (WIDTH - logoWidth) / 2);
        final int offsetY = Math.max(0, (HEIGHT - logoHeight) / 2);
        // "buffer" char by char
        for (int r = 0; r < LOGO_TEMPLATE.length; r++) {
            final String row = LOGO_TEMPLATE[r];
            final int y = offsetY + (r * 2);
            for (int c = 0; c < row.length(); c++) {
                if (row.charAt(c) != ' ') {
                    for (int sc = 0; sc < scaleX; sc++) {
                        final int x = offsetX + (c * scaleX) + sc;
                        if (x < WIDTH && y < HEIGHT) {
                            allPoints.add(new Point(x, y));
                        }
                    }
                }
            }
        }
        Collections.shuffle(allPoints);
        final int totalFrames = 60;
        final int pointsPerFrame = (allPoints.size() / totalFrames) + 1;
        int activeIndex = 0;
        List<Point> animatingPoints = new ArrayList<>();
        // render loop
        final StringBuilder renderBuffer = new StringBuilder();
        while (activeIndex < allPoints.size() || !animatingPoints.isEmpty()) {
            renderBuffer.setLength(0);
            for (int i = 0; i < pointsPerFrame && activeIndex < allPoints.size(); i++) {
                animatingPoints.add(allPoints.get(activeIndex++));
            }
            final List<Point> nextAnimating = new ArrayList<>();
            for (Point p : animatingPoints) {
                state[p.y][p.x]++;
                int s = state[p.y][p.x];
                renderBuffer.append(CSI).append(p.y + 1).append(";").append(p.x + 1).append("H")
                        .append(FADE_CHARS[s]);
                if (s < 4) {
                    nextAnimating.add(p);
                }
            }
            animatingPoints = nextAnimating;
            System.out.print(renderBuffer);
            System.out.flush();
            Thread.sleep(60);
        }
        // push cursor below
        System.out.print(CSI + HEIGHT + ";1H" + SHOW_CURSOR + COLOR_RESET);
        System.out.println();
    }
}
