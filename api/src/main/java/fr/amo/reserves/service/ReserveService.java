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
    private final PlanRepository plans;
    private final SuppressionRepository suppressions;

    public ReserveService(OperationRepository operations, LotRepository lots,
                          EntrepriseRepository entreprises, ReserveRepository reserves, PlanRepository plans,
                          SuppressionRepository suppressions) {
        this.plans = plans;
        this.suppressions = suppressions;
        this.operations = operations;
        this.lots = lots;
        this.entreprises = entreprises;
        this.reserves = reserves;
    }

    public Reserve get(Long id) {
        return reserves.findById(id).orElseThrow(() -> new NotFoundException("Réserve", id));
    }

    public Reserve creer(Long operationId, String description, Long lotId, Long entrepriseId,
                         Localisation localisation, Gravite gravite, Phase phase, LocalDate echeance,
                         Emplacement emplacement, String auteur) {
        return creer(null, operationId, description, lotId, entrepriseId, localisation, gravite, phase, echeance,
                emplacement, auteur);
    }

    public Reserve creer(String uuid, Long operationId, String description, Long lotId, Long entrepriseId,
                         Localisation localisation, Gravite gravite, Phase phase, LocalDate echeance,
                         Emplacement emplacement, String auteur) {
        Operation operation = operations.findById(operationId)
                .orElseThrow(() -> new NotFoundException("Opération", operationId));
        Reserve r = new Reserve();
        r.setOperation(operation);
        if (uuid != null && !uuid.isBlank()) {
            r.setUuid(uuid);
        }
        r.setNumero(reserves.maxNumero(operationId) + 1);
        appliquer(r, description, lotId, entrepriseId, localisation, gravite, phase, echeance, emplacement);
        HistoriqueReserve h = new HistoriqueReserve();
        h.setReserve(r);
        h.setStatutApres(StatutReserve.OUVERTE);
        h.setAuteur(auteur);
        h.setCommentaire("Création de la réserve");
        r.getHistorique().add(h);
        Reserve sauvee = reserves.save(r);
        reserves.flush();
        return sauvee;
    }

    public Reserve modifier(Long id, String description, Long lotId, Long entrepriseId,
                            Localisation localisation, Gravite gravite, Phase phase, LocalDate echeance,
                            Emplacement emplacement) {
        Reserve r = get(id);
        appliquer(r, description, lotId, entrepriseId, localisation, gravite, phase, echeance, emplacement);
        reserves.flush();
        return r;
    }

    private void appliquer(Reserve r, String description, Long lotId, Long entrepriseId,
                           Localisation localisation, Gravite gravite, Phase phase, LocalDate echeance,
                           Emplacement emplacement) {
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
        placer(r, emplacement);
    }

    /** Position d'une réserve sur un plan ; null pour la retirer du plan. */
    public record Emplacement(Long planId, Double x, Double y) {
    }

    private void placer(Reserve r, Emplacement e) {
        if (e == null || e.planId() == null) {
            r.setPlan(null);
            r.setPlanX(null);
            r.setPlanY(null);
            return;
        }
        Plan plan = plans.findById(e.planId()).orElseThrow(() -> new NotFoundException("Plan", e.planId()));
        if (!plan.getOperation().getId().equals(r.getOperation().getId())) {
            throw new IllegalArgumentException("Le plan " + e.planId() + " n'appartient pas à cette opération");
        }
        if (e.x() == null || e.y() == null || e.x() < 0 || e.x() > 1 || e.y() < 0 || e.y() > 1) {
            throw new IllegalArgumentException("La position sur le plan doit être comprise entre 0 et 1");
        }
        r.setPlan(plan);
        r.setPlanX(e.x());
        r.setPlanY(e.y());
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
        reserves.flush();
        return r;
    }

    /** Supprime la réserve et garde une trace pour les clients hors ligne. */
    public void supprimer(Reserve r) {
        if (r.getDatePv() != null) {
            throw new IllegalStateException("La réserve n°" + r.getNumero() + " figure dans le PV de réception du "
                    + r.getDatePv().format(java.time.format.DateTimeFormatter.ofPattern("dd/MM/yyyy"))
                    + " : elle ne peut pas être supprimée. Pour la solder, levez-la puis validez-la.");
        }
        Suppression s = new Suppression();
        s.setOperationId(r.getOperation().getId());
        s.setReserveUuid(r.getUuid());
        suppressions.save(s);
        reserves.delete(r);
    }
}
