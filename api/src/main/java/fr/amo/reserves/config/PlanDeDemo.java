package fr.amo.reserves.config;

import javax.imageio.ImageIO;
import java.awt.*;
import java.awt.image.BufferedImage;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.UncheckedIOException;
import java.util.LinkedHashMap;
import java.util.Map;

/** Dessine un plan d'étage simplifié (deux logements) pour les données de démo. */
final class PlanDeDemo {
    static final int LARGEUR = 1600;
    static final int HAUTEUR = 1000;

    /** Pièces du plan : nom -> rectangle en pixels. */
    final Map<String, Rectangle> pieces = new LinkedHashMap<>();
    final byte[] png;

    PlanDeDemo(String titre, String logementGauche, String logementDroite) {
        piece(logementGauche + " Séjour", 80, 120, 440, 380);
        piece(logementGauche + " Cuisine", 520, 120, 220, 380);
        piece(logementGauche + " Chambre 1", 80, 500, 300, 320);
        piece(logementGauche + " Chambre 2", 380, 500, 180, 320);
        piece(logementGauche + " WC", 560, 500, 180, 160);
        piece(logementGauche + " Entrée", 560, 660, 180, 160);
        piece("Palier", 740, 120, 120, 700);
        piece(logementDroite + " Entrée", 860, 660, 180, 160);
        piece(logementDroite + " WC", 860, 500, 180, 160);
        piece(logementDroite + " Chambre 2", 1040, 500, 180, 320);
        piece(logementDroite + " Chambre 1", 1220, 500, 300, 320);
        piece(logementDroite + " Cuisine", 860, 120, 220, 380);
        piece(logementDroite + " Séjour", 1080, 120, 440, 380);
        png = dessiner(titre, logementGauche, logementDroite);
    }

    private void piece(String nom, int x, int y, int w, int h) {
        pieces.put(nom, new Rectangle(x, y, w, h));
    }

    /** Position relative (0..1) d'un point dans une pièce, décalé pour éviter les superpositions. */
    double[] position(String piece, double dx, double dy) {
        Rectangle r = pieces.get(piece);
        if (r == null) {
            throw new IllegalArgumentException("Pièce inconnue : " + piece);
        }
        return new double[]{(r.getCenterX() + dx * r.width / 5) / LARGEUR, (r.getCenterY() + 20 + dy * r.height / 5) / HAUTEUR};
    }

    private byte[] dessiner(String titre, String gauche, String droite) {
        BufferedImage img = new BufferedImage(LARGEUR, HAUTEUR, BufferedImage.TYPE_INT_RGB);
        Graphics2D g = img.createGraphics();
        g.setRenderingHint(RenderingHints.KEY_ANTIALIASING, RenderingHints.VALUE_ANTIALIAS_ON);
        g.setRenderingHint(RenderingHints.KEY_TEXT_ANTIALIASING, RenderingHints.VALUE_TEXT_ANTIALIAS_ON);
        g.setColor(Color.WHITE);
        g.fillRect(0, 0, LARGEUR, HAUTEUR);

        g.setColor(new Color(0xEEF2F6));
        g.fill(pieces.get("Palier"));
        g.setColor(new Color(0x2B3A4A));
        g.setStroke(new BasicStroke(4));
        pieces.values().forEach(g::draw);
        g.setStroke(new BasicStroke(12));
        g.drawRect(80, 120, 1440, 700);

        g.setFont(new Font(Font.SANS_SERIF, Font.PLAIN, 22));
        g.setColor(new Color(0x52606D));
        pieces.forEach((nom, r) -> {
            String libelle = nom.replace(gauche + " ", "").replace(droite + " ", "");
            FontMetrics fm = g.getFontMetrics();
            g.drawString(libelle, (int) r.getCenterX() - fm.stringWidth(libelle) / 2, r.y + 34);
        });

        g.setFont(new Font(Font.SANS_SERIF, Font.BOLD, 34));
        g.setColor(new Color(0x334E68));
        g.drawString(titre, 80, 70);
        g.setFont(new Font(Font.SANS_SERIF, Font.BOLD, 28));
        g.drawString("Logement " + gauche, 80, 880);
        g.drawString("Logement " + droite, 1300, 880);
        g.setFont(new Font(Font.SANS_SERIF, Font.PLAIN, 18));
        g.drawString("Plan de démonstration - sans échelle", 80, 950);
        g.dispose();

        try {
            ByteArrayOutputStream out = new ByteArrayOutputStream();
            ImageIO.write(img, "png", out);
            return out.toByteArray();
        } catch (IOException e) {
            throw new UncheckedIOException(e);
        }
    }
}
