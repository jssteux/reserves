package fr.amo.reserves.service;

import org.springframework.stereotype.Service;

import javax.imageio.ImageIO;
import java.awt.Graphics2D;
import java.awt.RenderingHints;
import java.awt.image.BufferedImage;
import java.io.ByteArrayInputStream;
import java.io.ByteArrayOutputStream;
import java.io.IOException;

/** Redimensionnement des photos (vignette et taille moyenne). */
@Service
public class ImagesService {
    public static final int VIGNETTE = 320;
    public static final int MOYEN = 1024;

    /** Renvoie une version JPEG dont le plus grand côté vaut au plus {@code maxPx}, ou null si l'image est illisible. */
    public byte[] redimensionner(byte[] octets, int maxPx) {
        try {
            BufferedImage source = ImageIO.read(new ByteArrayInputStream(octets));
            if (source == null) {
                return null;
            }
            double ratio = Math.min(1.0, (double) maxPx / Math.max(source.getWidth(), source.getHeight()));
            int w = Math.max(1, (int) Math.round(source.getWidth() * ratio));
            int h = Math.max(1, (int) Math.round(source.getHeight() * ratio));
            BufferedImage cible = new BufferedImage(w, h, BufferedImage.TYPE_INT_RGB);
            Graphics2D g = cible.createGraphics();
            g.setRenderingHint(RenderingHints.KEY_INTERPOLATION, RenderingHints.VALUE_INTERPOLATION_BILINEAR);
            g.setRenderingHint(RenderingHints.KEY_RENDERING, RenderingHints.VALUE_RENDER_QUALITY);
            g.drawImage(source, 0, 0, w, h, java.awt.Color.WHITE, null);
            g.dispose();
            ByteArrayOutputStream out = new ByteArrayOutputStream();
            ImageIO.write(cible, "jpg", out);
            return out.toByteArray();
        } catch (IOException e) {
            return null;
        }
    }
}
