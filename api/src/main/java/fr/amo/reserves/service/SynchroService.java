package fr.amo.reserves.service;

import fr.amo.reserves.domain.Localisation;
import fr.amo.reserves.domain.OperationSynchro;
import fr.amo.reserves.domain.Reserve;
import fr.amo.reserves.repository.OperationSynchroRepository;
import fr.amo.reserves.repository.ReserveRepository;
import fr.amo.reserves.web.Dtos.*;
import fr.amo.reserves.web.Mapper;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;

import java.util.Objects;
import java.util.function.Function;

/**
 * Applique les opérations faites hors ligne sur le mobile.
 * Chaque opération est traitée dans sa propre transaction : une erreur n'annule pas les autres.
 * Une opération déjà traitée (même id) n'est pas rejouée : l'envoi est idempotent.
 */
@Service
public class SynchroService {
    public static final String OK = "OK";
    public static final String CONFLIT = "CONFLIT";
    public static final String ERREUR = "ERREUR";

    private final ReserveService service;
    private final ReserveRepository reserves;
    private final OperationSynchroRepository traitees;
    private final TransactionTemplate tx;
    private final Function<Reserve, ReserveDetailDto> mapper = Mapper::detail;

    public SynchroService(ReserveService service, ReserveRepository reserves, OperationSynchroRepository traitees,
                          PlatformTransactionManager tm) {
        this.service = service;
        this.reserves = reserves;
        this.traitees = traitees;
        this.tx = new TransactionTemplate(tm);
    }

    public ResultatSynchro appliquer(OperationSynchroInput op) {
        var dejaTraitee = traitees.findById(op.id());
        // Seuls les succès sont mémorisés : une opération refusée (transaction annulée) peut être renvoyée.
        if (dejaTraitee.isPresent() && OK.equals(dejaTraitee.get().getStatut())) {
            return new ResultatSynchro(op.id(), dejaTraitee.get().getStatut(), dejaTraitee.get().getMessage(),
                    etatActuel(op.reserveUuid()));
        }
        ResultatSynchro resultat;
        try {
            resultat = tx.execute(status -> executer(op));
        } catch (RuntimeException e) {
            resultat = new ResultatSynchro(op.id(), ERREUR, e.getMessage(), etatActuel(op.reserveUuid()));
        }
        if (OK.equals(Objects.requireNonNull(resultat).statut())) {
            memoriser(op, resultat);
        }
        return resultat;
    }

    private ResultatSynchro executer(OperationSynchroInput op) {
        Reserve existante = reserves.findByUuid(op.reserveUuid()).orElse(null);
        switch (op.type()) {
            case CREER -> {
                if (existante != null) {
                    return ok(op, existante);
                }
                ReserveInput in = exiger(op.reserve(), "Données de la réserve manquantes");
                return ok(op, service.creer(op.reserveUuid(), exiger(op.operationId(), "Opération manquante"),
                        in.description(), in.lotId(), in.entrepriseId(), localisation(in.localisation()),
                        in.gravite(), in.phase(), in.echeance(), emplacement(in), op.auteur()));
            }
            case MODIFIER -> {
                if (existante == null) {
                    throw new IllegalStateException("La réserve a été supprimée sur le serveur");
                }
                if (enConflit(op, existante)) {
                    return conflit(op, existante);
                }
                ReserveInput in = exiger(op.reserve(), "Données de la réserve manquantes");
                return ok(op, service.modifier(existante.getId(), in.description(), in.lotId(), in.entrepriseId(),
                        localisation(in.localisation()), in.gravite(), in.phase(), in.echeance(), emplacement(in)));
            }
            case TRANSITION -> {
                if (existante == null) {
                    throw new IllegalStateException("La réserve a été supprimée sur le serveur");
                }
                if (enConflit(op, existante)) {
                    return conflit(op, existante);
                }
                return ok(op, service.transition(existante.getId(),
                        exiger(op.action(), "Action manquante"), op.auteur(), op.commentaire()));
            }
            case SUPPRIMER -> {
                if (existante == null) {
                    return new ResultatSynchro(op.id(), OK, "Déjà supprimée", null);
                }
                if (enConflit(op, existante)) {
                    return conflit(op, existante);
                }
                service.supprimer(existante);
                return new ResultatSynchro(op.id(), OK, null, null);
            }
        }
        throw new IllegalArgumentException("Type inconnu : " + op.type());
    }

    private static boolean enConflit(OperationSynchroInput op, Reserve r) {
        return !op.forcer() && op.versionAttendue() != null && !op.versionAttendue().equals(r.getVersion());
    }

    private ResultatSynchro ok(OperationSynchroInput op, Reserve r) {
        return new ResultatSynchro(op.id(), OK, null, mapper.apply(r));
    }

    private ResultatSynchro conflit(OperationSynchroInput op, Reserve r) {
        return new ResultatSynchro(op.id(), CONFLIT,
                "La réserve n°" + r.getNumero() + " a été modifiée par quelqu'un d'autre depuis votre dernière synchronisation",
                mapper.apply(r));
    }

    private ReserveDetailDto etatActuel(String uuid) {
        return tx.execute(status -> reserves.findByUuid(uuid).map(mapper).orElse(null));
    }

    private void memoriser(OperationSynchroInput op, ResultatSynchro r) {
        tx.executeWithoutResult(status -> {
            OperationSynchro o = new OperationSynchro();
            o.setId(op.id());
            o.setStatut(r.statut());
            o.setMessage(r.message());
            o.setReserveUuid(op.reserveUuid());
            traitees.save(o);
        });
    }

    private static <T> T exiger(T valeur, String message) {
        if (valeur == null) {
            throw new IllegalArgumentException(message);
        }
        return valeur;
    }

    private static Localisation localisation(LocalisationDto l) {
        return l == null ? new Localisation() : new Localisation(l.batiment(), l.niveau(), l.local(), l.piece());
    }

    private static ReserveService.Emplacement emplacement(ReserveInput in) {
        return in.planId() == null ? null : new ReserveService.Emplacement(in.planId(), in.planX(), in.planY());
    }
}
