package fr.amo.reserves.service;

import com.lowagie.text.*;
import com.lowagie.text.pdf.PdfPCell;
import com.lowagie.text.pdf.PdfPTable;
import com.lowagie.text.pdf.PdfWriter;
import fr.amo.reserves.domain.Lot;
import fr.amo.reserves.domain.Operation;
import fr.amo.reserves.domain.PvReception;
import fr.amo.reserves.domain.Reserve;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.awt.Color;
import java.io.ByteArrayOutputStream;
import java.time.format.DateTimeFormatter;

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
                table.addCell(cellule(r.getDescription()));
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
        doc.close();
        return out.toByteArray();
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
