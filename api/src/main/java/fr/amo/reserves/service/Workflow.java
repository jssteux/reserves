package fr.amo.reserves.service;

import fr.amo.reserves.domain.ActionReserve;
import fr.amo.reserves.domain.StatutReserve;

import java.util.Arrays;
import java.util.List;
import java.util.Optional;

import static fr.amo.reserves.domain.StatutReserve.*;

/** Règles de transition entre statuts d'une réserve. */
public final class Workflow {
    private Workflow() {
    }

    public static Optional<StatutReserve> cible(StatutReserve depuis, ActionReserve action) {
        StatutReserve cible = switch (action) {
            case DEMARRER -> (depuis == OUVERTE || depuis == REFUSEE) ? EN_COURS : null;
            case LEVER -> (depuis == OUVERTE || depuis == EN_COURS || depuis == REFUSEE) ? LEVEE : null;
            case VALIDER -> depuis == LEVEE ? VALIDEE : null;
            case REFUSER -> depuis == LEVEE ? REFUSEE : null;
            case ROUVRIR -> depuis == VALIDEE ? OUVERTE : null;
        };
        return Optional.ofNullable(cible);
    }

    public static List<ActionReserve> actionsPossibles(StatutReserve statut) {
        return Arrays.stream(ActionReserve.values())
                .filter(a -> cible(statut, a).isPresent())
                .toList();
    }
}
