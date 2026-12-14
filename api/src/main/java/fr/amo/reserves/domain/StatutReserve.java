package fr.amo.reserves.domain;

/**
 * Cycle de vie d'une réserve.
 * OUVERTE -> EN_COURS -> LEVEE (déclarée par l'entreprise) -> VALIDEE ou REFUSEE (décision AMO).
 * Une réserve REFUSEE repart en EN_COURS.
 */
public enum StatutReserve {
    OUVERTE, EN_COURS, LEVEE, VALIDEE, REFUSEE;

    public boolean estSoldee() {
        return this == VALIDEE;
    }
}
