package fr.amo.reserves.web;

import fr.amo.reserves.domain.Entreprise;
import fr.amo.reserves.repository.EntrepriseRepository;
import fr.amo.reserves.service.NotFoundException;
import fr.amo.reserves.web.Dtos.EntrepriseDto;
import jakarta.validation.Valid;
import org.springframework.data.domain.Sort;
import org.springframework.http.HttpStatus;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

import java.util.List;

@RestController
@RequestMapping("/api/entreprises")
@Transactional
public class EntrepriseController {
    private final EntrepriseRepository entreprises;

    public EntrepriseController(EntrepriseRepository entreprises) {
        this.entreprises = entreprises;
    }

    @GetMapping
    public List<EntrepriseDto> lister() {
        return entreprises.findAll(Sort.by("raisonSociale")).stream().map(Mapper::entreprise).toList();
    }

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    public EntrepriseDto creer(@Valid @RequestBody EntrepriseDto in) {
        Entreprise e = new Entreprise();
        appliquer(e, in);
        return Mapper.entreprise(entreprises.save(e));
    }

    @PutMapping("/{id}")
    public EntrepriseDto modifier(@PathVariable Long id, @Valid @RequestBody EntrepriseDto in) {
        Entreprise e = entreprises.findById(id).orElseThrow(() -> new NotFoundException("Entreprise", id));
        appliquer(e, in);
        return Mapper.entreprise(e);
    }

    private static void appliquer(Entreprise e, EntrepriseDto in) {
        e.setRaisonSociale(in.raisonSociale());
        e.setContact(in.contact());
        e.setEmail(in.email());
        e.setTelephone(in.telephone());
    }
}
