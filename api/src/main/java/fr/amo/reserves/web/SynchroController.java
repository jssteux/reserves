package fr.amo.reserves.web;

import fr.amo.reserves.domain.Operation;
import fr.amo.reserves.domain.Reserve;
import fr.amo.reserves.domain.Suppression;
import fr.amo.reserves.repository.*;
import fr.amo.reserves.service.NotFoundException;
import fr.amo.reserves.service.SynchroService;
import fr.amo.reserves.web.Dtos.*;
import jakarta.validation.Valid;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.data.domain.Sort;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.stream.Collectors;

/** Endpoints du mode hors ligne : téléchargement d'une opération et envoi des modifications. */
@RestController
@RequestMapping("/api")
public class SynchroController {
    /** Recouvrement pour ne pas manquer une modification validée pendant la lecture précédente. */
    private static final long RECOUVREMENT_SECONDES = 5;

    private final SynchroService synchro;
    private final OperationRepository operations;
    private final LotRepository lots;
    private final EntrepriseRepository entreprises;
    private final PlanRepository plans;
    private final ReserveRepository reserves;
    private final SuppressionRepository suppressions;

    public SynchroController(SynchroService synchro, OperationRepository operations, LotRepository lots,
                             EntrepriseRepository entreprises, PlanRepository plans, ReserveRepository reserves,
                             SuppressionRepository suppressions) {
        this.synchro = synchro;
        this.operations = operations;
        this.lots = lots;
        this.entreprises = entreprises;
        this.plans = plans;
        this.reserves = reserves;
        this.suppressions = suppressions;
    }

    /** Réserve modifiée, ou citée par un PV enregistré depuis le seuil (elle n'est alors plus supprimable). */
    private static boolean modifieeDepuis(Reserve r, Instant seuil) {
        return (r.getDateModification() != null && r.getDateModification().isAfter(seuil))
                || r.getPvs().stream().anyMatch(pv -> pv.getDateCreation() != null && pv.getDateCreation().isAfter(seuil));
    }

    /** Envoi par lot des opérations faites hors ligne, traitées dans l'ordre. */
    @PostMapping("/synchro")
    public SynchroResultat synchroniser(@Valid @RequestBody SynchroInput in) {
        Instant maintenant = Instant.now();
        return new SynchroResultat(in.operations().stream().map(synchro::appliquer).toList(), maintenant);
    }

    /**
     * Données d'une opération pour le mode hors ligne. Sans {@code depuis} : tout.
     * Avec {@code depuis} (la dateServeur de l'appel précédent) : seulement les réserves modifiées ou supprimées.
     */
    @GetMapping("/operations/{id}/donnees")
    @Transactional(readOnly = true)
    public DonneesOperation donnees(@PathVariable Long id,
                                    @RequestParam(required = false)
                                    @DateTimeFormat(iso = DateTimeFormat.ISO.DATE_TIME) Instant depuis) {
        Instant maintenant = Instant.now();
        Operation op = operations.findById(id).orElseThrow(() -> new NotFoundException("Opération", id));
        List<Reserve> toutes = reserves.findByOperationIdOrderByNumeroAsc(id);
        Instant seuil = depuis == null ? null : depuis.minusSeconds(RECOUVREMENT_SECONDES);
        List<Reserve> modifiees = seuil == null ? toutes
                : toutes.stream().filter(r -> modifieeDepuis(r, seuil)).toList();
        Map<Long, List<Reserve>> parPlan = toutes.stream().filter(r -> r.getPlan() != null)
                .collect(Collectors.groupingBy(r -> r.getPlan().getId()));
        return new DonneesOperation(
                maintenant,
                Mapper.operation(op, toutes),
                lots.findByOperationIdOrderByNumeroAsc(id).stream().map(Mapper::lot).toList(),
                entreprises.findAll(Sort.by("raisonSociale")).stream().map(Mapper::entreprise).toList(),
                plans.findByOperationIdOrderByBatimentAscNiveauAscNomAsc(id).stream()
                        .map(p -> Mapper.plan(p, parPlan.getOrDefault(p.getId(), List.of()))).toList(),
                modifiees.stream().map(Mapper::detail).toList(),
                seuil == null ? List.of() : suppressions.findByOperationIdAndDateAfter(id, seuil).stream()
                        .map(Suppression::getReserveUuid).toList());
    }
}
