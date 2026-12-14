package fr.amo.reserves.domain;

import jakarta.persistence.*;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

import java.time.Instant;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;

/** Procès-verbal de réception : fige la liste des réserves à la date de réception. */
@Entity
@Getter
@Setter
@NoArgsConstructor
public class PvReception {
    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @ManyToOne(optional = false, fetch = FetchType.LAZY)
    private Operation operation;

    private LocalDate dateReception;

    /** Date d'enregistrement du PV, pour signaler au mobile les réserves qu'il fige. */
    private Instant dateCreation = Instant.now();

    /** Lot concerné, ou null pour une réception tous lots. */
    @ManyToOne(fetch = FetchType.LAZY)
    private Lot lot;

    @Column(length = 4000)
    private String observations;

    /** Délai accordé pour lever les réserves, en jours. */
    private Integer delaiLeveeJours;

    /** Joindre l'annexe photographique (photos et extrait de plan). Null = oui, pour les PV existants. */
    private Boolean avecPhotos;

    public boolean inclurePhotos() {
        return avecPhotos == null || avecPhotos;
    }

    @ManyToMany
    @OrderBy("numero ASC")
    private List<Reserve> reserves = new ArrayList<>();

    public boolean isAvecReserves() {
        return !reserves.isEmpty();
    }
}
