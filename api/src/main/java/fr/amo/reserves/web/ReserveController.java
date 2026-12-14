package fr.amo.reserves.web;

import fr.amo.reserves.domain.*;
import fr.amo.reserves.repository.PhotoRepository;
import fr.amo.reserves.repository.ReserveRepository;
import fr.amo.reserves.service.ImagesService;
import fr.amo.reserves.service.NotFoundException;
import fr.amo.reserves.service.ReserveService;
import fr.amo.reserves.web.Dtos.*;
import jakarta.validation.Valid;
import org.springframework.http.*;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.multipart.MultipartFile;

import java.io.IOException;
import java.util.List;
import java.util.Locale;
import java.util.stream.Stream;

@RestController
@RequestMapping("/api")
@Transactional
public class ReserveController {
    private final ReserveService service;
    private final ReserveRepository reserves;
    private final PhotoRepository photos;
    private final ImagesService images;

    public ReserveController(ReserveService service, ReserveRepository reserves, PhotoRepository photos,
                             ImagesService images) {
        this.images = images;
        this.service = service;
        this.reserves = reserves;
        this.photos = photos;
    }

    /** Liste filtrable des réserves d'une opération. */
    @GetMapping("/operations/{operationId}/reserves")
    @Transactional(readOnly = true)
    public List<ReserveDto> lister(@PathVariable Long operationId,
                                   @RequestParam(required = false) Long lotId,
                                   @RequestParam(required = false) Long entrepriseId,
                                   @RequestParam(required = false) List<StatutReserve> statut,
                                   @RequestParam(required = false) Phase phase,
                                   @RequestParam(required = false) Boolean enRetard,
                                   @RequestParam(required = false) Boolean nonSoldees,
                                   @RequestParam(required = false) Long planId,
                                   @RequestParam(required = false) String q) {
        Stream<Reserve> s = reserves.findByOperationIdOrderByNumeroAsc(operationId).stream();
        if (lotId != null) {
            s = s.filter(r -> r.getLot().getId().equals(lotId));
        }
        if (entrepriseId != null) {
            s = s.filter(r -> r.getEntreprise() != null && r.getEntreprise().getId().equals(entrepriseId));
        }
        if (statut != null && !statut.isEmpty()) {
            s = s.filter(r -> statut.contains(r.getStatut()));
        }
        if (phase != null) {
            s = s.filter(r -> r.getPhase() == phase);
        }
        if (Boolean.TRUE.equals(enRetard)) {
            s = s.filter(Reserve::estEnRetard);
        }
        if (Boolean.TRUE.equals(nonSoldees)) {
            s = s.filter(r -> !r.getStatut().estSoldee());
        }
        if (planId != null) {
            s = s.filter(r -> r.getPlan() != null && r.getPlan().getId().equals(planId));
        }
        if (q != null && !q.isBlank()) {
            String needle = q.toLowerCase(Locale.FRENCH);
            s = s.filter(r -> (r.getDescription() + " " + r.getLocalisation().libelle())
                    .toLowerCase(Locale.FRENCH).contains(needle));
        }
        return s.map(Mapper::reserve).toList();
    }

    @PostMapping("/operations/{operationId}/reserves")
    @ResponseStatus(HttpStatus.CREATED)
    public ReserveDetailDto creer(@PathVariable Long operationId, @Valid @RequestBody ReserveInput in,
                                  @RequestHeader(value = "X-Utilisateur", required = false) String auteur) {
        return Mapper.detail(service.creer(in.uuid(), operationId, in.description(), in.lotId(), in.entrepriseId(),
                localisation(in.localisation()), in.gravite(), in.phase(), in.echeance(), emplacement(in), auteur));
    }

    @GetMapping("/reserves/{id}")
    @Transactional(readOnly = true)
    public ReserveDetailDto get(@PathVariable Long id) {
        return Mapper.detail(service.get(id));
    }

    @PutMapping("/reserves/{id}")
    public ReserveDetailDto modifier(@PathVariable Long id, @Valid @RequestBody ReserveInput in) {
        return Mapper.detail(service.modifier(id, in.description(), in.lotId(), in.entrepriseId(),
                localisation(in.localisation()), in.gravite(), in.phase(), in.echeance(), emplacement(in)));
    }

    @DeleteMapping("/reserves/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void supprimer(@PathVariable Long id) {
        service.supprimer(service.get(id));
    }

    @PostMapping("/reserves/{id}/transitions")
    public ReserveDetailDto transition(@PathVariable Long id, @Valid @RequestBody TransitionInput in) {
        return Mapper.detail(service.transition(id, in.action(), in.auteur(), in.commentaire()));
    }

    @PostMapping(value = "/reserves/{id}/photos", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    @ResponseStatus(HttpStatus.CREATED)
    public PhotoDto ajouterPhoto(@PathVariable Long id, @RequestParam("fichier") MultipartFile fichier,
                                 @RequestParam(defaultValue = "false") boolean preuveLevee,
                                 @RequestParam(required = false) String uuid) throws IOException {
        if (fichier.isEmpty()) {
            throw new IllegalArgumentException("Fichier vide");
        }
        // Idempotent : un renvoi de la même photo (même uuid) ne crée pas de doublon.
        if (uuid != null && !uuid.isBlank()) {
            var existante = photos.findByUuid(uuid);
            if (existante.isPresent()) {
                return Mapper.photo(existante.get());
            }
        }
        Reserve r = service.get(id);
        Photo p = new Photo();
        if (uuid != null && !uuid.isBlank()) {
            p.setUuid(uuid);
        }
        p.setReserve(r);
        p.setNomFichier(fichier.getOriginalFilename());
        p.setContentType(fichier.getContentType() == null ? MediaType.IMAGE_JPEG_VALUE : fichier.getContentType());
        p.setPreuveLevee(preuveLevee);
        p.setContenu(fichier.getBytes());
        p.setVignette(images.redimensionner(p.getContenu(), ImagesService.VIGNETTE));
        p.setMoyen(images.redimensionner(p.getContenu(), ImagesService.MOYEN));
        r.getPhotos().add(p);
        r.setDateModification(java.time.Instant.now());
        return Mapper.photo(photos.save(p));
    }

    /** Image d'une photo ; taille = vignette, moyen ou original (défaut). */
    @GetMapping("/photos/{id}")
    @Transactional
    public ResponseEntity<byte[]> photo(@PathVariable Long id, @RequestParam(defaultValue = "original") String taille) {
        Photo p = photos.findById(id).orElseThrow(() -> new NotFoundException("Photo", id));
        byte[] octets = switch (taille) {
            case "vignette" -> {
                if (p.getVignette() == null) {
                    p.setVignette(images.redimensionner(p.getContenu(), ImagesService.VIGNETTE));
                }
                yield p.getVignette();
            }
            case "moyen" -> {
                if (p.getMoyen() == null) {
                    p.setMoyen(images.redimensionner(p.getContenu(), ImagesService.MOYEN));
                }
                yield p.getMoyen();
            }
            default -> null;
        };
        boolean redimensionnee = octets != null;
        return ResponseEntity.ok()
                .contentType(redimensionnee ? MediaType.IMAGE_JPEG : MediaType.parseMediaType(p.getContentType()))
                .cacheControl(CacheControl.maxAge(java.time.Duration.ofDays(30)))
                .body(redimensionnee ? octets : p.getContenu());
    }

    @DeleteMapping("/photos/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void supprimerPhoto(@PathVariable Long id) {
        Photo p = photos.findById(id).orElseThrow(() -> new NotFoundException("Photo", id));
        p.getReserve().getPhotos().remove(p);
        p.getReserve().setDateModification(java.time.Instant.now());
    }

    private static ReserveService.Emplacement emplacement(ReserveInput in) {
        return in.planId() == null ? null : new ReserveService.Emplacement(in.planId(), in.planX(), in.planY());
    }

    private static Localisation localisation(LocalisationDto l) {
        return l == null ? new Localisation() : new Localisation(l.batiment(), l.niveau(), l.local(), l.piece());
    }
}
