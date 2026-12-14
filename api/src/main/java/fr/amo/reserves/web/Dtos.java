package fr.amo.reserves.web;

import fr.amo.reserves.domain.*;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;

import java.time.Instant;
import java.time.LocalDate;
import java.util.List;

/** Objets échangés avec l'application Flutter. */
public final class Dtos {
    private Dtos() {
    }

    public record Compteurs(long total, long nonSoldees, long enRetard, long aValider, long validees) {
    }

    public record OperationDto(Long id, String nom, String adresse, String maitreOuvrage,
                               LocalDate dateReception, LocalDate finGpa, Compteurs compteurs) {
    }

    public record OperationInput(@NotBlank String nom, String adresse, String maitreOuvrage,
                                 LocalDate dateReception) {
    }

    public record EntrepriseDto(Long id, @NotBlank String raisonSociale, String contact,
                                String email, String telephone) {
    }

    public record LotDto(Long id, String numero, String nom, Long entrepriseId, String entrepriseNom) {
    }

    public record LotInput(String numero, @NotBlank String nom, Long entrepriseId) {
    }

    public record LocalisationDto(String batiment, String niveau, String local, String piece, String libelle) {
    }

    public record ReserveDto(Long id, Long operationId, int numero, String description,
                             Long lotId, String lotLibelle, Long entrepriseId, String entrepriseNom,
                             LocalisationDto localisation, Gravite gravite, Phase phase, StatutReserve statut,
                             LocalDate echeance, boolean enRetard, Instant dateCreation,
                             Instant dateLevee, Instant dateValidation,
                             List<ActionReserve> actionsPossibles,
                             Long planId, Double planX, Double planY) {
    }

    public record PhotoDto(Long id, String nomFichier, String contentType, Instant dateAjout,
                           boolean preuveLevee, String url) {
    }

    public record HistoriqueDto(Instant date, StatutReserve statutAvant, StatutReserve statutApres,
                                String auteur, String commentaire) {
    }

    public record ReserveDetailDto(ReserveDto reserve, List<PhotoDto> photos, List<HistoriqueDto> historique) {
    }

    public record ReserveInput(@NotBlank String description, @NotNull Long lotId, Long entrepriseId,
                               @Valid LocalisationDto localisation, Gravite gravite, Phase phase,
                               LocalDate echeance, Long planId, Double planX, Double planY) {
    }

    public record PlanDto(Long id, Long operationId, String nom, String batiment, String niveau,
                          int largeur, int hauteur, String imageUrl, long nbReserves, long nbNonSoldees) {
    }

    public record TransitionInput(@NotNull ActionReserve action, String auteur, String commentaire) {
    }

    public record LigneAvancement(Long id, String libelle, long total, long nonSoldees, long enRetard,
                                  long aValider, long validees) {
    }

    public record TableauDeBordDto(OperationDto operation, List<LigneAvancement> parLot,
                                   List<LigneAvancement> parEntreprise) {
    }

    public record PvDto(Long id, Long operationId, LocalDate dateReception, Long lotId, String lotLibelle,
                        String observations, Integer delaiLeveeJours, boolean avecReserves, int nbReserves,
                        boolean avecPhotos, String pdfUrl) {
    }

    public record PvInput(@NotNull LocalDate dateReception, Long lotId, String observations,
                          Integer delaiLeveeJours, Boolean avecPhotos) {
    }
}
