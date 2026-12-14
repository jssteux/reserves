package fr.amo.reserves.web;

import fr.amo.reserves.domain.*;
import fr.amo.reserves.repository.*;
import fr.amo.reserves.service.NotFoundException;
import fr.amo.reserves.web.Dtos.*;
import jakarta.validation.Valid;
import org.springframework.http.HttpStatus;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

import java.util.*;
import java.util.function.Function;
import java.util.stream.Collectors;

@RestController
@RequestMapping("/api/operations")
@Transactional
public class OperationController {
    private final OperationRepository operations;
    private final ReserveRepository reserves;
    private final LotRepository lots;
    private final EntrepriseRepository entreprises;

    public OperationController(OperationRepository operations, ReserveRepository reserves,
                               LotRepository lots, EntrepriseRepository entreprises) {
        this.operations = operations;
        this.reserves = reserves;
        this.lots = lots;
        this.entreprises = entreprises;
    }

    @GetMapping
    @Transactional(readOnly = true)
    public List<OperationDto> lister() {
        Map<Long, List<Reserve>> parOperation = reserves.findAll().stream()
                .collect(Collectors.groupingBy(r -> r.getOperation().getId()));
        return operations.findAll().stream()
                .map(o -> Mapper.operation(o, parOperation.getOrDefault(o.getId(), List.of())))
                .toList();
    }

    @GetMapping("/{id}")
    @Transactional(readOnly = true)
    public OperationDto get(@PathVariable Long id) {
        return Mapper.operation(operation(id), reserves.findByOperationIdOrderByNumeroAsc(id));
    }

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    public OperationDto creer(@Valid @RequestBody OperationInput in) {
        Operation o = new Operation();
        appliquer(o, in);
        return Mapper.operation(operations.save(o), List.of());
    }

    @PutMapping("/{id}")
    public OperationDto modifier(@PathVariable Long id, @Valid @RequestBody OperationInput in) {
        Operation o = operation(id);
        appliquer(o, in);
        return Mapper.operation(o, reserves.findByOperationIdOrderByNumeroAsc(id));
    }

    private static void appliquer(Operation o, OperationInput in) {
        o.setNom(in.nom());
        o.setAdresse(in.adresse());
        o.setMaitreOuvrage(in.maitreOuvrage());
        o.setDateReception(in.dateReception());
    }

    @GetMapping("/{id}/tableau-de-bord")
    @Transactional(readOnly = true)
    public TableauDeBordDto tableauDeBord(@PathVariable Long id) {
        Operation o = operation(id);
        List<Reserve> liste = reserves.findByOperationIdOrderByNumeroAsc(id);

        List<LigneAvancement> parLot = lots.findByOperationIdOrderByNumeroAsc(id).stream()
                .map(l -> ligne(l.getId(), Mapper.libelleLot(l),
                        liste.stream().filter(r -> r.getLot().getId().equals(l.getId())).toList()))
                .toList();

        Map<Long, Entreprise> ents = liste.stream().map(Reserve::getEntreprise).filter(Objects::nonNull)
                .collect(Collectors.toMap(Entreprise::getId, Function.identity(), (a, b) -> a, LinkedHashMap::new));
        List<LigneAvancement> parEntreprise = ents.values().stream()
                .map(e -> ligne(e.getId(), e.getRaisonSociale(), liste.stream()
                        .filter(r -> r.getEntreprise() != null && r.getEntreprise().getId().equals(e.getId())).toList()))
                .sorted(Comparator.comparingLong(LigneAvancement::nonSoldees).reversed())
                .toList();

        return new TableauDeBordDto(Mapper.operation(o, liste), parLot, parEntreprise);
    }

    private static LigneAvancement ligne(Long id, String libelle, List<Reserve> rs) {
        Compteurs c = Mapper.compteurs(rs);
        return new LigneAvancement(id, libelle, c.total(), c.nonSoldees(), c.enRetard(), c.aValider(), c.validees());
    }

    @GetMapping("/{id}/lots")
    @Transactional(readOnly = true)
    public List<LotDto> lots(@PathVariable Long id) {
        operation(id);
        return lots.findByOperationIdOrderByNumeroAsc(id).stream().map(Mapper::lot).toList();
    }

    @PostMapping("/{id}/lots")
    @ResponseStatus(HttpStatus.CREATED)
    public LotDto creerLot(@PathVariable Long id, @Valid @RequestBody LotInput in) {
        Lot l = new Lot();
        l.setOperation(operation(id));
        l.setNumero(in.numero());
        l.setNom(in.nom());
        if (in.entrepriseId() != null) {
            l.setEntreprise(entreprises.findById(in.entrepriseId())
                    .orElseThrow(() -> new NotFoundException("Entreprise", in.entrepriseId())));
        }
        return Mapper.lot(lots.save(l));
    }

    private Operation operation(Long id) {
        return operations.findById(id).orElseThrow(() -> new NotFoundException("Opération", id));
    }
}
