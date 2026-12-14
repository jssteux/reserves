package fr.amo.reserves;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.MediaType;
import org.springframework.mock.web.MockMultipartFile;
import org.springframework.test.web.servlet.MockMvc;

import static org.assertj.core.api.Assertions.assertThat;
import static org.hamcrest.Matchers.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

@SpringBootTest
@AutoConfigureMockMvc
class ApiTest {
    @Autowired
    MockMvc mvc;
    @Autowired
    ObjectMapper json;

    JsonNode body(org.springframework.test.web.servlet.ResultActions r) throws Exception {
        return json.readTree(r.andReturn().getResponse().getContentAsString());
    }

    long premiereOperation() throws Exception {
        return body(mvc.perform(get("/api/operations")).andExpect(status().isOk())).get(0).get("id").asLong();
    }

    @Test
    void listeLesOperationsDeDemoAvecCompteurs() throws Exception {
        mvc.perform(get("/api/operations"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$", hasSize(greaterThanOrEqualTo(2))))
                .andExpect(jsonPath("$[0].compteurs.total", greaterThan(0)))
                .andExpect(jsonPath("$[0].finGpa", notNullValue()));
    }

    @Test
    void tableauDeBordParLotEtEntreprise() throws Exception {
        long op = premiereOperation();
        mvc.perform(get("/api/operations/{id}/tableau-de-bord", op))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.parLot", hasSize(5)))
                .andExpect(jsonPath("$.parEntreprise", not(empty())));
    }

    @Test
    void cycleDeVieCompletDUneReserve() throws Exception {
        long op = premiereOperation();
        long lot = body(mvc.perform(get("/api/operations/{id}/lots", op))).get(0).get("id").asLong();

        JsonNode creee = body(mvc.perform(post("/api/operations/{id}/reserves", op)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"description":"Plinthe décollée","lotId":%d,
                                 "localisation":{"batiment":"A","niveau":"R+1","local":"A11","piece":"Entrée"},
                                 "gravite":"MINEURE","phase":"RECEPTION","echeance":"2030-01-01"}
                                """.formatted(lot)))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.reserve.statut").value("OUVERTE"))
                .andExpect(jsonPath("$.reserve.entrepriseNom", notNullValue()))
                .andExpect(jsonPath("$.reserve.localisation.libelle").value("A / R+1 / A11 / Entrée")));
        long id = creee.get("reserve").get("id").asLong();

        mvc.perform(multipart("/api/reserves/{id}/photos", id)
                        .file(new MockMultipartFile("fichier", "p.jpg", "image/jpeg", new byte[]{1, 2, 3})))
                .andExpect(status().isCreated());

        // Validation impossible avant levée
        transition(id, "VALIDER", null).andExpect(status().isConflict());
        transition(id, "LEVER", "Recollée").andExpect(jsonPath("$.reserve.statut").value("LEVEE"));
        // Refus sans motif interdit
        transition(id, "REFUSER", null).andExpect(status().isBadRequest());
        transition(id, "REFUSER", "Toujours décollée").andExpect(jsonPath("$.reserve.statut").value("REFUSEE"));
        transition(id, "LEVER", "Reprise").andExpect(status().isOk());
        transition(id, "VALIDER", "OK").andExpect(jsonPath("$.reserve.statut").value("VALIDEE"))
                .andExpect(jsonPath("$.reserve.actionsPossibles", contains("ROUVRIR")));

        mvc.perform(get("/api/reserves/{id}", id))
                .andExpect(jsonPath("$.photos", hasSize(1)))
                .andExpect(jsonPath("$.historique", hasSize(5)));
    }

    org.springframework.test.web.servlet.ResultActions transition(long id, String action, String commentaire) throws Exception {
        return mvc.perform(post("/api/reserves/{id}/transitions", id)
                .contentType(MediaType.APPLICATION_JSON)
                .content(json.writeValueAsString(java.util.Map.of("action", action,
                        "commentaire", commentaire == null ? "" : commentaire))));
    }

    @Test
    void plansDeDemoAvecReservesPlacees() throws Exception {
        long op = premiereOperation();
        JsonNode plans = body(mvc.perform(get("/api/operations/{id}/plans", op))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$", hasSize(3)))
                .andExpect(jsonPath("$[0].largeur").value(1600)));
        long planId = plans.get(0).get("id").asLong();
        mvc.perform(get("/api/plans/{id}/image", planId))
                .andExpect(status().isOk())
                .andExpect(content().contentType(MediaType.IMAGE_PNG));
        mvc.perform(get("/api/operations/{id}/reserves", op).param("planId", String.valueOf(planId)))
                .andExpect(jsonPath("$", not(empty())))
                .andExpect(jsonPath("$[*].planX", everyItem(both(greaterThanOrEqualTo(0.0)).and(lessThanOrEqualTo(1.0)))));
    }

    @Test
    void importerUnPlanEtYPlacerUneReserve() throws Exception {
        long op = premiereOperation();
        java.awt.image.BufferedImage img = new java.awt.image.BufferedImage(40, 20, java.awt.image.BufferedImage.TYPE_INT_RGB);
        java.io.ByteArrayOutputStream png = new java.io.ByteArrayOutputStream();
        javax.imageio.ImageIO.write(img, "png", png);
        JsonNode plan = body(mvc.perform(multipart("/api/operations/{id}/plans", op)
                        .file(new MockMultipartFile("fichier", "plan.png", "image/png", png.toByteArray()))
                        .param("nom", "Sous-sol").param("batiment", "A").param("niveau", "R-1"))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.largeur").value(40))
                .andExpect(jsonPath("$.hauteur").value(20)));
        long planId = plan.get("id").asLong();
        long lot = body(mvc.perform(get("/api/operations/{id}/lots", op))).get(0).get("id").asLong();

        mvc.perform(post("/api/operations/{id}/reserves", op).contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"description":"x","lotId":%d,"planId":%d,"planX":1.5,"planY":0.5}
                                """.formatted(lot, planId)))
                .andExpect(status().isBadRequest());
        long id = body(mvc.perform(post("/api/operations/{id}/reserves", op).contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"description":"Infiltration","lotId":%d,"planId":%d,"planX":0.25,"planY":0.75}
                                """.formatted(lot, planId)))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.reserve.planId").value(planId))
                .andExpect(jsonPath("$.reserve.planX").value(0.25))).get("reserve").get("id").asLong();

        mvc.perform(multipart("/api/operations/{id}/plans", op)
                        .file(new MockMultipartFile("fichier", "plan.pdf", "application/pdf", "%PDF-1.4".getBytes()))
                        .param("nom", "PDF"))
                .andExpect(status().isBadRequest());

        mvc.perform(delete("/api/plans/{id}", planId)).andExpect(status().isNoContent());
        mvc.perform(get("/api/reserves/{id}", id)).andExpect(jsonPath("$.reserve.planId").value(nullValue()));
    }

    @Test
    void filtresEnRetardEtStatut() throws Exception {
        long op = premiereOperation();
        mvc.perform(get("/api/operations/{id}/reserves", op).param("enRetard", "true"))
                .andExpect(jsonPath("$[*].enRetard", everyItem(is(true))))
                .andExpect(jsonPath("$", not(empty())));
        mvc.perform(get("/api/operations/{id}/reserves", op).param("statut", "LEVEE"))
                .andExpect(jsonPath("$[*].statut", everyItem(is("LEVEE"))));
    }

    @Test
    void pvDeReceptionEtPdfAvecAnnexePhotographique() throws Exception {
        long op = premiereOperation();
        // Une photo sur une réserve non soldée placée sur un plan
        JsonNode placee = body(mvc.perform(get("/api/operations/{id}/reserves", op)
                .param("nonSoldees", "true").param("planId", "1"))).get(0);
        java.awt.image.BufferedImage img = new java.awt.image.BufferedImage(320, 240, java.awt.image.BufferedImage.TYPE_INT_RGB);
        java.io.ByteArrayOutputStream jpg = new java.io.ByteArrayOutputStream();
        javax.imageio.ImageIO.write(img, "jpg", jpg);
        mvc.perform(multipart("/api/reserves/{id}/photos", placee.get("id").asLong())
                        .file(new MockMultipartFile("fichier", "constat.jpg", "image/jpeg", jpg.toByteArray())))
                .andExpect(status().isCreated());

        JsonNode pv = body(mvc.perform(post("/api/operations/{id}/pv", op)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"dateReception\":\"2026-12-01\",\"delaiLeveeJours\":60}"))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.avecReserves").value(true))
                .andExpect(jsonPath("$.avecPhotos").value(true)));
        byte[] pdf = mvc.perform(get(pv.get("pdfUrl").asText()))
                .andExpect(status().isOk())
                .andExpect(content().contentType(MediaType.APPLICATION_PDF))
                .andReturn().getResponse().getContentAsByteArray();
        assertThat(new String(pdf, 0, 5)).isEqualTo("%PDF-");
        com.lowagie.text.pdf.PdfReader reader = new com.lowagie.text.pdf.PdfReader(pdf);
        assertThat(reader.getNumberOfPages()).isGreaterThanOrEqualTo(2);
        StringBuilder texte = new StringBuilder();
        var extracteur = new com.lowagie.text.pdf.parser.PdfTextExtractor(reader);
        for (int page = 1; page <= reader.getNumberOfPages(); page++) {
            texte.append(extracteur.getTextFromPage(page));
        }
        assertThat(texte.toString()).contains("ANNEXE PHOTOGRAPHIQUE").contains("Constat du").contains("Plan B")
                .contains("voir annexe photographique");

        JsonNode sansPhotos = body(mvc.perform(post("/api/operations/{id}/pv", op)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"dateReception\":\"2026-12-01\",\"avecPhotos\":false}"))
                .andExpect(jsonPath("$.avecPhotos").value(false)));
        byte[] pdf2 = mvc.perform(get(sansPhotos.get("pdfUrl").asText())).andReturn().getResponse().getContentAsByteArray();
        assertThat(new com.lowagie.text.pdf.PdfReader(pdf2).getNumberOfPages()).isLessThan(reader.getNumberOfPages());
    }
}
