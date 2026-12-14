package fr.amo.reserves.web;

import fr.amo.reserves.domain.*;
import fr.amo.reserves.service.Workflow;
import fr.amo.reserves.web.Dtos.*;

import java.util.Collection;

final class Mapper {
    private Mapper() {
    }

    static String libelleLot(Lot lot) {
        if (lot == null) {
            return null;
        }
        return lot.getNumero() == null ? lot.getNom() : lot.getNumero() + " - " + lot.getNom();
    }

    static Compteurs compteurs(Collection<Reserve> reserves) {
        long total = reserves.size();
        long nonSoldees = reserves.stream().filter(r -> !r.getStatut().estSoldee()).count();
        long enRetard = reserves.stream().filter(Reserve::estEnRetard).count();
        long aValider = reserves.stream().filter(r -> r.getStatut() == StatutReserve.LEVEE).count();
        long validees = total - nonSoldees;
        return new Compteurs(total, nonSoldees, enRetard, aValider, validees);
    }

    static OperationDto operation(Operation o, Collection<Reserve> reserves) {
        return new OperationDto(o.getId(), o.getNom(), o.getAdresse(), o.getMaitreOuvrage(),
                o.getDateReception(), o.getFinGpa(), compteurs(reserves));
    }

    static EntrepriseDto entreprise(Entreprise e) {
        return new EntrepriseDto(e.getId(), e.getRaisonSociale(), e.getContact(), e.getEmail(), e.getTelephone());
    }

    static LotDto lot(Lot l) {
        Entreprise e = l.getEntreprise();
        return new LotDto(l.getId(), l.getNumero(), l.getNom(),
                e == null ? null : e.getId(), e == null ? null : e.getRaisonSociale());
    }

    static LocalisationDto localisation(Localisation l) {
        if (l == null) {
            return new LocalisationDto(null, null, null, null, "");
        }
        return new LocalisationDto(l.getBatiment(), l.getNiveau(), l.getLocal(), l.getPiece(), l.libelle());
    }

    static ReserveDto reserve(Reserve r) {
        Entreprise e = r.getEntreprise();
        return new ReserveDto(r.getId(), r.getOperation().getId(), r.getNumero(), r.getDescription(),
                r.getLot().getId(), libelleLot(r.getLot()),
                e == null ? null : e.getId(), e == null ? null : e.getRaisonSociale(),
                localisation(r.getLocalisation()), r.getGravite(), r.getPhase(), r.getStatut(),
                r.getEcheance(), r.estEnRetard(), r.getDateCreation(), r.getDateLevee(), r.getDateValidation(),
                Workflow.actionsPossibles(r.getStatut()),
                r.getPlan() == null ? null : r.getPlan().getId(), r.getPlanX(), r.getPlanY());
    }

    static PhotoDto photo(Photo p) {
        return new PhotoDto(p.getId(), p.getNomFichier(), p.getContentType(), p.getDateAjout(),
                p.isPreuveLevee(), "/api/photos/" + p.getId());
    }

    static HistoriqueDto historique(HistoriqueReserve h) {
        return new HistoriqueDto(h.getDate(), h.getStatutAvant(), h.getStatutApres(), h.getAuteur(), h.getCommentaire());
    }

    static ReserveDetailDto detail(Reserve r) {
        return new ReserveDetailDto(reserve(r),
                r.getPhotos().stream().map(Mapper::photo).toList(),
                r.getHistorique().stream().map(Mapper::historique).toList());
    }

    static PlanDto plan(Plan p, Collection<Reserve> reserves) {
        return new PlanDto(p.getId(), p.getOperation().getId(), p.getNom(), p.getBatiment(), p.getNiveau(),
                p.getLargeur(), p.getHauteur(), "/api/plans/" + p.getId() + "/image", reserves.size(),
                reserves.stream().filter(r -> !r.getStatut().estSoldee()).count());
    }

    static PvDto pv(PvReception pv) {
        return new PvDto(pv.getId(), pv.getOperation().getId(), pv.getDateReception(),
                pv.getLot() == null ? null : pv.getLot().getId(), libelleLot(pv.getLot()),
                pv.getObservations(), pv.getDelaiLeveeJours(), pv.isAvecReserves(), pv.getReserves().size(),
                pv.inclurePhotos(), "/api/pv/" + pv.getId() + "/pdf");
    }
}
