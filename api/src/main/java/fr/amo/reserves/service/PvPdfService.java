package fr.amo.reserves.service;

import com.lowagie.text.*;
import com.lowagie.text.pdf.PdfPCell;
import com.lowagie.text.pdf.PdfPTable;
import com.lowagie.text.pdf.PdfWriter;
import fr.amo.reserves.domain.*;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import javax.imageio.ImageIO;
import java.awt.BasicStroke;
import java.awt.Color;
import java.awt.Graphics2D;
import java.awt.RenderingHints;
import java.awt.image.BufferedImage;
import java.io.ByteArrayInputStream;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.time.ZoneId;
import java.time.format.DateTimeFormatter;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.List;

/** Génère le procès-verbal de réception au format PDF. */
@Service
public class PvPdfService {
    private static final DateTimeFormatter JJ_MM_AAAA = DateTimeFormatter.ofPattern("dd/MM/yyyy");
    private static final Font TITRE = FontFactory.getFont(FontFactory.HELVETICA_BOLD, 16);
    private static final Font GRAS = FontFactory.getFont(FontFactory.HELVETICA_BOLD, 10);
    private static final Font NORMAL = FontFactory.getFont(FontFactory.HELVETICA, 10);
    private static final Font PETIT = FontFactory.getFont(FontFactory.HELVETICA, 8);
    private static final Font ENTETE = FontFactory.getFont(FontFactory.HELVETICA_BOLD, 8, Color.WHITE);

    @Transactional(readOnly = true)
    public byte[] generer(PvReception pv) {
        Operation op = pv.getOperation();
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        Document doc = new Document(PageSize.A4.rotate(), 36, 36, 36, 36);
        PdfWriter.getInstance(doc, out);
        doc.open();

        Paragraph titre = new Paragraph("PROCÈS-VERBAL DE RÉCEPTION DES TRAVAUX", TITRE);
        titre.setAlignment(Element.ALIGN_CENTER);
        titre.setSpacingAfter(12);
        doc.add(titre);

        doc.add(ligne("Opération : ", op.getNom()));
        doc.add(ligne("Adresse : ", op.getAdresse()));
        doc.add(ligne("Maître d'ouvrage : ", op.getMaitreOuvrage()));
        Lot lot = pv.getLot();
        doc.add(ligne("Lot(s) : ", lot == null ? "Tous lots" : lot.getNumero() + " - " + lot.getNom()
                + (lot.getEntreprise() == null ? "" : " (" + lot.getEntreprise().getRaisonSociale() + ")")));
        doc.add(ligne("Date de réception : ", pv.getDateReception().format(JJ_MM_AAAA)));
        doc.add(ligne("Fin de la garantie de parfait achèvement : ",
                pv.getDateReception().plusYears(1).format(JJ_MM_AAAA)));

        Paragraph decision = new Paragraph(pv.isAvecReserves()
                ? "Le maître d'ouvrage déclare prononcer la réception AVEC les " + pv.getReserves().size()
                  + " réserve(s) listée(s) ci-dessous."
                : "Le maître d'ouvrage déclare prononcer la réception SANS réserve.", GRAS);
        decision.setSpacingBefore(10);
        decision.setSpacingAfter(4);
        doc.add(decision);
        if (pv.isAvecReserves() && pv.getDelaiLeveeJours() != null) {
            doc.add(new Paragraph("Les entreprises s'engagent à lever ces réserves dans un délai de "
                    + pv.getDelaiLeveeJours() + " jours à compter de la présente réception.", NORMAL));
        }
        if (pv.getObservations() != null && !pv.getObservations().isBlank()) {
            doc.add(ligne("Observations : ", pv.getObservations()));
        }

        if (pv.isAvecReserves()) {
            PdfPTable table = new PdfPTable(new float[]{4, 20, 32, 18, 8, 8, 10});
            table.setWidthPercentage(100);
            table.setSpacingBefore(10);
            for (String h : new String[]{"N°", "Localisation", "Description", "Lot / Entreprise", "Gravité", "Échéance", "Statut"}) {
                PdfPCell c = new PdfPCell(new Phrase(h, ENTETE));
                c.setBackgroundColor(new Color(0x33, 0x4E, 0x68));
                c.setPadding(4);
                table.addCell(c);
            }
            for (Reserve r : pv.getReserves()) {
                table.addCell(cellule(String.valueOf(r.getNumero())));
                table.addCell(cellule(r.getLocalisation() == null ? "" : r.getLocalisation().libelle()));
                table.addCell(cellule(r.getDescription()
                        + (pv.inclurePhotos() && aDesIllustrations(r) ? "\n(voir annexe photographique)" : "")));
                table.addCell(cellule(r.getLot().getNom()
                        + (r.getEntreprise() == null ? "" : "\n" + r.getEntreprise().getRaisonSociale())));
                table.addCell(cellule(r.getGravite().name().charAt(0) + r.getGravite().name().substring(1).toLowerCase()));
                table.addCell(cellule(r.getEcheance() == null ? "" : r.getEcheance().format(JJ_MM_AAAA)));
                table.addCell(cellule(switch (r.getStatut()) {
                    case OUVERTE -> "Ouverte";
                    case EN_COURS -> "En cours";
                    case LEVEE -> "Levée, à valider";
                    case VALIDEE -> "Validée";
                    case REFUSEE -> "Levée refusée";
                }));
            }
            doc.add(table);
        }

        PdfPTable signatures = new PdfPTable(3);
        signatures.setWidthPercentage(100);
        signatures.setSpacingBefore(24);
        for (String s : new String[]{"Le maître d'ouvrage", "L'AMO / maître d'œuvre", "L'entreprise"}) {
            PdfPCell c = new PdfPCell(new Phrase(s + "\n\n\n\n", NORMAL));
            c.setMinimumHeight(70);
            signatures.addCell(c);
        }
        doc.add(signatures);

        if (pv.inclurePhotos()) {
            annexePhotographique(doc, pv);
        }
        doc.close();
        return out.toByteArray();
    }

    private static final int COLONNES = 4;
    private static final float LARGEUR_VIGNETTE = 175;
    private static final float HAUTEUR_VIGNETTE = 130;
    private static final DateTimeFormatter JJ_MM = DateTimeFormatter.ofPattern("dd/MM/yyyy").withZone(ZoneId.of("Europe/Paris"));

    private static boolean aDesIllustrations(Reserve r) {
        return !r.getPhotos().isEmpty() || (r.getPlan() != null && r.getPlanX() != null && r.getPlanY() != null);
    }

    /** Une fiche par réserve illustrée : extrait de plan puis photos (constat, puis levée). */
    private void annexePhotographique(Document doc, PvReception pv) {
        List<Reserve> illustrees = pv.getReserves().stream().filter(PvPdfService::aDesIllustrations).toList();
        if (illustrees.isEmpty()) {
            return;
        }
        doc.newPage();
        Paragraph titre = new Paragraph("ANNEXE PHOTOGRAPHIQUE", TITRE);
        titre.setAlignment(Element.ALIGN_CENTER);
        titre.setSpacingAfter(10);
        doc.add(titre);

        for (Reserve r : illustrees) {
            PdfPTable bloc = new PdfPTable(COLONNES);
            bloc.setWidthPercentage(100);
            bloc.setSpacingBefore(8);
            bloc.setKeepTogether(true);

            PdfPCell entete = new PdfPCell();
            entete.setColspan(COLONNES);
            entete.setBackgroundColor(new Color(0xEE, 0xF2, 0xF6));
            entete.setPadding(5);
            Paragraph p = new Paragraph();
            p.add(new Chunk("Réserve n°" + r.getNumero() + " - ", GRAS));
            p.add(new Chunk(r.getDescription(), NORMAL));
            entete.addElement(p);
            entete.addElement(new Paragraph(String.join(" · ", List.of(
                    r.getLocalisation() == null ? "" : r.getLocalisation().libelle(),
                    r.getLot().getNom(),
                    r.getEntreprise() == null ? "" : r.getEntreprise().getRaisonSociale())), PETIT));
            bloc.addCell(entete);

            List<PdfPCell> vignettes = new ArrayList<>();
            if (r.getPlan() != null && r.getPlanX() != null && r.getPlanY() != null) {
                vignettes.add(vignette(extraitDePlan(r), "Plan " + r.getPlan().getNom()));
            }
            r.getPhotos().stream()
                    .sorted(Comparator.comparing(Photo::isPreuveLevee).thenComparing(Photo::getDateAjout))
                    .forEach(ph -> vignettes.add(vignette(ph.getMoyen() != null ? ph.getMoyen() : ph.getContenu(),
                            (ph.isPreuveLevee() ? "Levée du " : "Constat du ") + JJ_MM.format(ph.getDateAjout()))));
            vignettes.forEach(bloc::addCell);
            int reste = vignettes.size() % COLONNES;
            for (int i = 0; reste != 0 && i < COLONNES - reste; i++) {
                PdfPCell vide = new PdfPCell();
                vide.setBorder(Rectangle.NO_BORDER);
                bloc.addCell(vide);
            }
            doc.add(bloc);
        }
    }

    private static PdfPCell vignette(byte[] octets, String legende) {
        PdfPCell c = new PdfPCell();
        c.setPadding(4);
        c.setHorizontalAlignment(Element.ALIGN_CENTER);
        try {
            Image img = Image.getInstance(octets);
            img.scaleToFit(LARGEUR_VIGNETTE, HAUTEUR_VIGNETTE);
            img.setAlignment(Element.ALIGN_CENTER);
            c.addElement(img);
        } catch (Exception e) {
            c.addElement(new Paragraph("Image non affichable (format non pris en charge)", PETIT));
        }
        Paragraph l = new Paragraph(legende, PETIT);
        l.setAlignment(Element.ALIGN_CENTER);
        c.addElement(l);
        return c;
    }

    /** Recadre le plan autour de la réserve et y dessine son repère. */
    private static byte[] extraitDePlan(Reserve r) {
        try {
            BufferedImage plan = ImageIO.read(new ByteArrayInputStream(r.getPlan().getContenu()));
            if (plan == null) {
                return new byte[0];
            }
            int w = plan.getWidth(), h = plan.getHeight();
            int cw = Math.max(1, (int) (w * 0.45)), ch = Math.max(1, (int) (cw * HAUTEUR_VIGNETTE / LARGEUR_VIGNETTE));
            ch = Math.min(ch, h);
            int px = (int) (r.getPlanX() * w), py = (int) (r.getPlanY() * h);
            int x0 = Math.clamp(px - cw / 2, 0, Math.max(0, w - cw)), y0 = Math.clamp(py - ch / 2, 0, Math.max(0, h - ch));

            BufferedImage extrait = new BufferedImage(Math.min(cw, w), ch, BufferedImage.TYPE_INT_RGB);
            Graphics2D g = extrait.createGraphics();
            g.setRenderingHint(RenderingHints.KEY_ANTIALIASING, RenderingHints.VALUE_ANTIALIAS_ON);
            g.drawImage(plan, -x0, -y0, null);
            int rayon = Math.max(10, cw / 30);
            g.setColor(new Color(0xD3, 0x2F, 0x2F));
            g.fillOval(px - x0 - rayon, py - y0 - rayon, 2 * rayon, 2 * rayon);
            g.setColor(Color.WHITE);
            g.setStroke(new BasicStroke(Math.max(2, rayon / 5f)));
            g.drawOval(px - x0 - rayon, py - y0 - rayon, 2 * rayon, 2 * rayon);
            String n = String.valueOf(r.getNumero());
            g.setFont(new java.awt.Font(java.awt.Font.SANS_SERIF, java.awt.Font.BOLD, rayon));
            var fm = g.getFontMetrics();
            g.drawString(n, px - x0 - fm.stringWidth(n) / 2, py - y0 + fm.getAscent() / 2 - 2);
            g.dispose();

            ByteArrayOutputStream out = new ByteArrayOutputStream();
            ImageIO.write(extrait, "png", out);
            return out.toByteArray();
        } catch (IOException e) {
            return new byte[0];
        }
    }

    private static Paragraph ligne(String libelle, String valeur) {
        Paragraph p = new Paragraph();
        p.add(new Chunk(libelle, GRAS));
        p.add(new Chunk(valeur == null ? "" : valeur, NORMAL));
        return p;
    }

    private static PdfPCell cellule(String texte) {
        PdfPCell c = new PdfPCell(new Phrase(texte, PETIT));
        c.setPadding(3);
        return c;
    }
}
