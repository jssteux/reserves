package fr.amo.reserves.domain;

/** Transitions possibles sur une réserve. */
public enum ActionReserve {
    /** L'entreprise prend en charge la réserve. */
    DEMARRER,
    /** L'entreprise déclare la réserve levée. */
    LEVER,
    /** L'AMO valide la levée. */
    VALIDER,
    /** L'AMO refuse la levée. */
    REFUSER,
    /** Réouverture d'une réserve validée (ex. désordre réapparu en GPA). */
    ROUVRIR
}
