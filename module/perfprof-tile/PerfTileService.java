package org.creek.perfprof.tile;

import android.os.Handler;
import android.os.Looper;
import android.service.quicksettings.Tile;
import android.service.quicksettings.TileService;

import java.io.BufferedReader;
import java.io.File;
import java.io.FileOutputStream;
import java.io.FileReader;
import java.io.InputStreamReader;
import java.nio.charset.StandardCharsets;

/**
 * Quick Settings tile for the perfprof KernelSU module.
 *
 * Shows mode=... / effective=... from /data/local/tmp/perfprof.state (world-readable, written by
 * perfprof itself). A tap drops "toggle" into /data/local/tmp/perfprof.req, which the module's
 * root service loop (service.sh, 4 s tick) picks up and executes - so the tile needs no root
 * grant of its own.
 */
public class PerfTileService extends TileService {
    private static final String STATE = "/data/local/tmp/perfprof.state";
    private static final String REQ = "/data/local/tmp/perfprof.req";

    private String readState(String key) {
        try (BufferedReader br = new BufferedReader(new FileReader(STATE))) {
            String line;
            while ((line = br.readLine()) != null) {
                int i = line.indexOf('=');
                if (i > 0 && line.substring(0, i).equals(key)) {
                    return line.substring(i + 1).trim();
                }
            }
        } catch (Exception ignored) {
        }
        return "";
    }

    private void update() {
        Tile t = getQsTile();
        if (t == null) return;
        String mode = readState("mode");
        String eff = readState("effective");
        if (mode.isEmpty()) mode = "unknown";
        boolean game = "game".equals(eff);
        t.setState(game ? Tile.STATE_ACTIVE : Tile.STATE_INACTIVE);
        t.setLabel("PerfProf: " + mode);
        t.setSubtitle(game ? "performance" : "normal");
        t.updateTile();
    }

    @Override
    public void onStartListening() {
        super.onStartListening();
        update();
    }

    @Override
    public void onClick() {
        super.onClick();
        new Thread(new Runnable() {
            @Override
            public void run() {
                String before = readState("mode") + "|" + readState("effective");
                try {
                    File f = new File(REQ);
                    try (FileOutputStream os = new FileOutputStream(f)) {
                        os.write("toggle\n".getBytes(StandardCharsets.UTF_8));
                    }
                    f.setReadable(true, false);
                    for (int i = 0; i < 20; i++) {
                        Thread.sleep(500);
                        String now = readState("mode") + "|" + readState("effective");
                        if (!now.equals(before)) break;
                    }
                } catch (Exception ignored) {
                }
                new Handler(Looper.getMainLooper()).post(new Runnable() {
                    @Override
                    public void run() {
                        update();
                    }
                });
            }
        }).start();
    }
}
