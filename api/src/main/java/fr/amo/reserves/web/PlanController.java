package fr.amo.reserves.web;

import fr.amo.reserves.domain.Operation;
import fr.amo.reserves.domain.Plan;
import fr.amo.reserves.domain.Reserve;
import fr.amo.reserves.repository.OperationRepository;
import fr.amo.reserves.repository.PlanRepository;
import fr.amo.reserves.repository.ReserveRepository;
import fr.amo.reserves.service.NotFoundException;
import fr.amo.reserves.web.Dtos.PlanDto;
import org.springframework.http.*;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.multipart.MultipartFile;

import javax.imageio.ImageIO;
import java.awt.image.BufferedImage;
import java.io.ByteArrayInputStream;
import java.io.IOException;
import java.time.Duration;
import java.util.List;
import java.util.Map;
import java.util.stream.Collectors;

@RestController
@RequestMapping("/api")
@Transactional
public class PlanController {
    private final PlanRepository plans;
    private final OperationRepository operations;
    private final ReserveRepository reserves;

    public PlanController(PlanRepository plans, OperationRepository operations, ReserveRepository reserves) {
        this.plans = plans;
        this.operations = operations;
        this.reserves = reserves;
    }

    @GetMapping("/operations/{operationId}/plans")
    @Transactional(readOnly = true)
    public List<PlanDto> lister(@PathVariable Long operationId) {
        Map<Long, List<Reserve>> parPlan = reserves.findByOperationIdOrderByNumeroAsc(operationId).stream()
                .filter(r -> r.getPlan() != null)
                .collect(Collectors.groupingBy(r -> r.getPlan().getId()));
        return plans.findByOperationIdOrderByBatimentAscNiveauAscNomAsc(operationId).stream()
                .map(p -> Mapper.plan(p, parPlan.getOrDefault(p.getId(), List.of())))
                .toList();
    }

    /** Import d'un plan au format image (PNG ou JPEG). */
    @PostMapping(value = "/operations/{operationId}/plans", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    @ResponseStatus(HttpStatus.CREATED)
    public PlanDto importer(@PathVariable Long operationId,
                            @RequestParam("fichier") MultipartFile fichier,
                            @RequestParam String nom,
                            @RequestParam(required = false) String batiment,
                            @RequestParam(required = false) String niveau) throws IOException {
        Operation op = operations.findById(operationId)
                .orElseThrow(() -> new NotFoundException("Opération", operationId));
        byte[] octets = fichier.getBytes();
        BufferedImage image = ImageIO.read(new ByteArrayInputStream(octets));
        if (image == null) {
            throw new IllegalArgumentException("Format de plan non reconnu : importer une image PNG ou JPEG");
        }
        Plan p = new Plan();
        p.setOperation(op);
        p.setNom(nom);
        p.setBatiment(batiment);
        p.setNiveau(niveau);
        p.setContentType(fichier.getContentType() == null || !fichier.getContentType().startsWith("image/")
                ? MediaType.IMAGE_PNG_VALUE : fichier.getContentType());
        p.setLargeur(image.getWidth());
        p.setHauteur(image.getHeight());
        p.setContenu(octets);
        return Mapper.plan(plans.save(p), List.of());
    }

    @GetMapping("/plans/{id}/image")
    @Transactional(readOnly = true)
    public ResponseEntity<byte[]> image(@PathVariable Long id) {
        Plan p = plans.findById(id).orElseThrow(() -> new NotFoundException("Plan", id));
        return ResponseEntity.ok()
                .contentType(MediaType.parseMediaType(p.getContentType()))
                .cacheControl(CacheControl.maxAge(Duration.ofDays(30)))
                .body(p.getContenu());
    }

    /** Supprime le plan ; les réserves qui y étaient placées restent, sans position. */
    @DeleteMapping("/plans/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void supprimer(@PathVariable Long id) {
        Plan p = plans.findById(id).orElseThrow(() -> new NotFoundException("Plan", id));
        reserves.findByOperationIdOrderByNumeroAsc(p.getOperation().getId()).stream()
                .filter(r -> r.getPlan() != null && r.getPlan().getId().equals(id))
                .forEach(r -> {
                    r.setPlan(null);
                    r.setPlanX(null);
                    r.setPlanY(null);
                });
        plans.delete(p);
    }
}
