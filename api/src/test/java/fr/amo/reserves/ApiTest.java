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
    void filtresEnRetardEtStatut() throws Exception {
        long op = premiereOperation();
        mvc.perform(get("/api/operations/{id}/reserves", op).param("enRetard", "true"))
                .andExpect(jsonPath("$[*].enRetard", everyItem(is(true))))
                .andExpect(jsonPath("$", not(empty())));
        mvc.perform(get("/api/operations/{id}/reserves", op).param("statut", "LEVEE"))
                .andExpect(jsonPath("$[*].statut", everyItem(is("LEVEE"))));
    }

    @Test
    void pvDeReceptionEtPdf() throws Exception {
        long op = premiereOperation();
        JsonNode pv = body(mvc.perform(post("/api/operations/{id}/pv", op)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"dateReception\":\"2026-12-01\",\"delaiLeveeJours\":60}"))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.avecReserves").value(true)));
        byte[] pdf = mvc.perform(get(pv.get("pdfUrl").asText()))
                .andExpect(status().isOk())
                .andExpect(content().contentType(MediaType.APPLICATION_PDF))
                .andReturn().getResponse().getContentAsByteArray();
        assertThat(new String(pdf, 0, 5)).isEqualTo("%PDF-");
    }
}
