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
import org.springframework.test.web.servlet.ResultActions;

import javax.imageio.ImageIO;
import java.awt.image.BufferedImage;
import java.io.ByteArrayInputStream;
import java.io.ByteArrayOutputStream;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.hamcrest.Matchers.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

@SpringBootTest
@AutoConfigureMockMvc
class SynchroTest {
    @org.springframework.beans.factory.annotation.Autowired
    fr.amo.reserves.repository.OperationSynchroRepository traitees;

    @Autowired
    MockMvc mvc;
    @Autowired
    ObjectMapper json;

    JsonNode body(ResultActions r) throws Exception {
        return json.readTree(r.andReturn().getResponse().getContentAsString());
    }

    JsonNode donnees(long op, String depuis) throws Exception {
        var req = get("/api/operations/{id}/donnees", op);
        if (depuis != null) {
            req.param("depuis", depuis);
        }
        return body(mvc.perform(req).andExpect(status().isOk()));
    }

    JsonNode synchro(Map<String, Object>... ops) throws Exception {
        return body(mvc.perform(post("/api/synchro").contentType(MediaType.APPLICATION_JSON)
                .content(json.writeValueAsString(Map.of("operations", List.of(ops))))).andExpect(status().isOk()))
                .get("resultats");
    }

    @Test
    void telechargementPuisSynchronisationIncrementale() throws Exception {
        JsonNode complet = donnees(1, null);
        assertThat(complet.get("reserves").size()).isGreaterThan(5);
        assertThat(complet.get("plans").size()).isEqualTo(3);
        assertThat(complet.get("reserves").get(0).get("reserve").get("uuid").asText()).hasSize(36);
        assertThat(complet.get("reserves").get(0).get("reserve").get("version").isNumber()).isTrue();
        long lotId = complet.get("lots").get(0).get("id").asLong();
        String t0 = complet.get("dateServeur").asText();

        // Création hors ligne : uuid choisi par le client, numéro attribué par le serveur
        String uuid = UUID.randomUUID().toString();
        String opId = UUID.randomUUID().toString();
        Map<String, Object> creation = Map.of("id", opId, "type", "CREER", "operationId", 1, "reserveUuid", uuid,
                "auteur", "Mobile",
                "reserve", Map.of("description", "Créée hors ligne", "lotId", lotId,
                        "localisation", Map.of("batiment", "A", "niveau", "R+1")));
        JsonNode r1 = synchro(creation).get(0);
        assertThat(r1.get("statut").asText()).isEqualTo("OK");
        int numero = r1.get("reserve").get("reserve").get("numero").asInt();
        assertThat(numero).isPositive();
        long version = r1.get("reserve").get("reserve").get("version").asLong();

        // Renvoi de la même opération (réseau coupé avant la réponse) : pas de doublon
        JsonNode r1bis = synchro(creation).get(0);
        assertThat(r1bis.get("statut").asText()).isEqualTo("OK");
        assertThat(r1bis.get("reserve").get("reserve").get("numero").asInt()).isEqualTo(numero);

        // Modification à jour, puis une autre basée sur l'ancienne version : conflit
        JsonNode r2 = synchro(Map.of("id", UUID.randomUUID().toString(), "type", "MODIFIER", "reserveUuid", uuid,
                "versionAttendue", version,
                "reserve", Map.of("description", "Modifiée", "lotId", lotId))).get(0);
        assertThat(r2.get("statut").asText()).isEqualTo("OK");
        assertThat(r2.get("reserve").get("reserve").get("version").asLong()).isGreaterThan(version);

        String opConflit = UUID.randomUUID().toString();
        Map<String, Object> enRetard = Map.of("id", opConflit, "type", "MODIFIER", "reserveUuid", uuid,
                "versionAttendue", version, "reserve", Map.of("description", "Version téléphone", "lotId", lotId));
        JsonNode r3 = synchro(enRetard).get(0);
        assertThat(r3.get("statut").asText()).isEqualTo("CONFLIT");
        assertThat(r3.get("reserve").get("reserve").get("description").asText()).isEqualTo("Modifiée");

        // L'utilisateur choisit de garder sa version : renvoi forcé
        JsonNode r4 = synchro(Map.of("id", opConflit, "type", "MODIFIER", "reserveUuid", uuid, "forcer", true,
                "versionAttendue", version, "reserve", Map.of("description", "Version téléphone", "lotId", lotId))).get(0);
        assertThat(r4.get("statut").asText()).isEqualTo("OK");
        assertThat(r4.get("reserve").get("reserve").get("description").asText()).isEqualTo("Version téléphone");

        // Transition impossible : erreur mémorisée, et le renvoi renvoie la même erreur
        String opErreur = UUID.randomUUID().toString();
        Map<String, Object> valider = Map.of("id", opErreur, "type", "TRANSITION", "reserveUuid", uuid,
                "forcer", true, "action", "VALIDER");
        assertThat(synchro(valider).get(0).get("statut").asText()).isEqualTo("ERREUR");
        assertThat(synchro(valider).get(0).get("statut").asText()).isEqualTo("ERREUR");

        // Incrémental : la réserve modifiée revient, la suppression est signalée
        JsonNode delta = donnees(1, t0);
        assertThat(delta.get("reserves").findValuesAsText("uuid")).contains(uuid);

        String t1 = delta.get("dateServeur").asText();
        assertThat(synchro(Map.of("id", UUID.randomUUID().toString(), "type", "SUPPRIMER", "reserveUuid", uuid,
                "forcer", true)).get(0).get("statut").asText()).isEqualTo("OK");
        JsonNode delta2 = donnees(1, t1);
        assertThat(delta2.get("reservesSupprimees").findValuesAsText("uuid")).isEmpty();
        assertThat(delta2.get("reservesSupprimees").toString()).contains(uuid);
    }

    @Test
    void photoEnvoyeeDeuxFoisNEstStockeeQuUneFoisAvecVignette() throws Exception {
        long reserveId = donnees(1, null).get("reserves").get(0).get("reserve").get("id").asLong();
        BufferedImage img = new BufferedImage(1600, 1200, BufferedImage.TYPE_INT_RGB);
        ByteArrayOutputStream jpg = new ByteArrayOutputStream();
        ImageIO.write(img, "jpg", jpg);
        String uuid = UUID.randomUUID().toString();
        JsonNode p1 = null;
        for (int i = 0; i < 2; i++) {
            p1 = body(mvc.perform(multipart("/api/reserves/{id}/photos", reserveId)
                            .file(new MockMultipartFile("fichier", "a.jpg", "image/jpeg", jpg.toByteArray()))
                            .param("uuid", uuid))
                    .andExpect(status().isCreated()));
        }
        mvc.perform(get("/api/reserves/{id}", reserveId))
                .andExpect(jsonPath("$.photos[?(@.uuid == '" + uuid + "')]", hasSize(1)));
        byte[] vignette = mvc.perform(get(p1.get("vignetteUrl").asText()))
                .andExpect(content().contentType(MediaType.IMAGE_JPEG))
                .andReturn().getResponse().getContentAsByteArray();
        BufferedImage v = ImageIO.read(new ByteArrayInputStream(vignette));
        assertThat(v.getWidth()).isEqualTo(320);
        byte[] moyen = mvc.perform(get(p1.get("moyenUrl").asText())).andReturn().getResponse().getContentAsByteArray();
        assertThat(ImageIO.read(new ByteArrayInputStream(moyen)).getWidth()).isEqualTo(1024);
    }

    @Test
    void uneReserveCiteeDansUnPvPeutEtreSupprimeeEtEnEstRetiree() throws Exception {
        String t0 = donnees(1, null).get("dateServeur").asText();
        JsonNode pv = body(mvc.perform(post("/api/operations/{id}/pv", 1).contentType(MediaType.APPLICATION_JSON)
                .content("{\"dateReception\":\"2026-12-14\"}")).andExpect(status().isCreated()));
        int avant = pv.get("nbReserves").asInt();
        assertThat(avant).isGreaterThan(0);

        // Le mobile apprend quelles réserves figurent dans le PV
        JsonNode citee = null;
        for (JsonNode d : donnees(1, t0).get("reserves")) {
            if (!d.get("reserve").get("datePv").isNull()) {
                citee = d.get("reserve");
            }
        }
        assertThat(citee).isNotNull();

        // Un refus mémorisé par une version précédente ne bloque pas le renvoi de la même opération
        String idOp = UUID.randomUUID().toString();
        fr.amo.reserves.domain.OperationSynchro refus = new fr.amo.reserves.domain.OperationSynchro();
        refus.setId(idOp);
        refus.setStatut("ERREUR");
        refus.setMessage("Referential integrity constraint violation");
        refus.setReserveUuid(citee.get("uuid").asText());
        traitees.save(refus);
        JsonNode r = synchro(Map.of("id", idOp, "type", "SUPPRIMER",
                "reserveUuid", citee.get("uuid").asText(), "forcer", true)).get(0);
        assertThat(r.get("statut").asText()).isEqualTo("OK");

        JsonNode pvs = body(mvc.perform(get("/api/operations/{id}/pv", 1)));
        for (JsonNode p : pvs) {
            if (p.get("id").asLong() == pv.get("id").asLong()) {
                assertThat(p.get("nbReserves").asInt()).isEqualTo(avant - 1);
            }
        }
        mvc.perform(get(pv.get("pdfUrl").asText())).andExpect(status().isOk());
    }
}
