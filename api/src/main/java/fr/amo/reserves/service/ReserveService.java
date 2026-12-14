package fr.amo.reserves.service;

import fr.amo.reserves.domain.*;
import fr.amo.reserves.repository.*;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.time.LocalDate;

@Service
@Transactional
public class ReserveService {
    private final OperationRepository operations;
    private final LotRepository lots;
    private final EntrepriseRepository entreprises;
    private final ReserveRepository reserves;

    public ReserveService(OperationRepository operations, LotRepository lots,
                          EntrepriseRepository entreprises, ReserveRepository reserves) {
        this.operations = operations;
        this.lots = lots;
        this.entreprises = entreprises;
        this.reserves = reserves;
    }

    public Reserve get(Long id) {
        return reserves.findById(id).orElseThrow(() -> new NotFoundException("Réserve", id));
    }

    public Reserve creer(Long operationId, String description, Long lotId, Long entrepriseId,
                         Localisation localisation, Gravite gravite, Phase phase, LocalDate echeance, String auteur) {
        Operation operation = operations.findById(operationId)
                .orElseThrow(() -> new NotFoundException("Opération", operationId));
        Reserve r = new Reserve();
        r.setOperation(operation);
        r.setNumero(reserves.maxNumero(operationId) + 1);
        appliquer(r, description, lotId, entrepriseId, localisation, gravite, phase, echeance);
        HistoriqueReserve h = new HistoriqueReserve();
        h.setReserve(r);
        h.setStatutApres(StatutReserve.OUVERTE);
        h.setAuteur(auteur);
        h.setCommentaire("Création de la réserve");
        r.getHistorique().add(h);
        return reserves.save(r);
    }

    public Reserve modifier(Long id, String description, Long lotId, Long entrepriseId,
                            Localisation localisation, Gravite gravite, Phase phase, LocalDate echeance) {
        Reserve r = get(id);
        appliquer(r, description, lotId, entrepriseId, localisation, gravite, phase, echeance);
        return r;
    }

    private void appliquer(Reserve r, String description, Long lotId, Long entrepriseId,
                           Localisation localisation, Gravite gravite, Phase phase, LocalDate echeance) {
        Lot lot = lots.findById(lotId).orElseThrow(() -> new NotFoundException("Lot", lotId));
        if (!lot.getOperation().getId().equals(r.getOperation().getId())) {
            throw new IllegalArgumentException("Le lot " + lotId + " n'appartient pas à cette opération");
        }
        r.setDescription(description);
        r.setLot(lot);
        r.setEntreprise(entrepriseId != null
                ? entreprises.findById(entrepriseId).orElseThrow(() -> new NotFoundException("Entreprise", entrepriseId))
                : lot.getEntreprise());
        r.setLocalisation(localisation != null ? localisation : new Localisation());
        if (gravite != null) {
            r.setGravite(gravite);
        }
        if (phase != null) {
            r.setPhase(phase);
        }
        r.setEcheance(echeance);
    }

    public Reserve transition(Long id, ActionReserve action, String auteur, String commentaire) {
        Reserve r = get(id);
        StatutReserve avant = r.getStatut();
        StatutReserve apres = Workflow.cible(avant, action).orElseThrow(() -> new IllegalStateException(
                "Action " + action + " impossible depuis le statut " + avant));
        if (action == ActionReserve.REFUSER && (commentaire == null || commentaire.isBlank())) {
            throw new IllegalArgumentException("Un motif est obligatoire pour refuser une levée");
        }
        r.setStatut(apres);
        switch (action) {
            case LEVER -> r.setDateLevee(Instant.now());
            case VALIDER -> r.setDateValidation(Instant.now());
            case ROUVRIR -> {
                r.setDateLevee(null);
                r.setDateValidation(null);
            }
            default -> {
            }
        }
        HistoriqueReserve h = new HistoriqueReserve();
        h.setReserve(r);
        h.setStatutAvant(avant);
        h.setStatutApres(apres);
        h.setAuteur(auteur);
        h.setCommentaire(commentaire);
        r.getHistorique().add(h);
        return r;
    }
}
