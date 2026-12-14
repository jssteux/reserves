package fr.amo.reserves.domain;

import jakarta.persistence.*;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

import java.time.Instant;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;

@Entity
@Getter
@Setter
@NoArgsConstructor
@Table(uniqueConstraints = @UniqueConstraint(columnNames = {"operation_id", "numero"}))
public class Reserve {
    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @ManyToOne(optional = false, fetch = FetchType.LAZY)
    private Operation operation;

    /** Numéro séquentiel dans l'opération. */
    private int numero;

    @Column(nullable = false, length = 2000)
    private String description;

    @ManyToOne(optional = false, fetch = FetchType.LAZY)
    private Lot lot;

    /** Entreprise responsable ; par défaut celle du lot. */
    @ManyToOne(fetch = FetchType.LAZY)
    private Entreprise entreprise;

    @Embedded
    private Localisation localisation = new Localisation();

    /** Position sur un plan, en coordonnées relatives (0 à 1) depuis le coin haut gauche. */
    @ManyToOne(fetch = FetchType.LAZY)
    private Plan plan;
    private Double planX;
    private Double planY;

    @Enumerated(EnumType.STRING)
    private Gravite gravite = Gravite.MINEURE;

    @Enumerated(EnumType.STRING)
    private Phase phase = Phase.RECEPTION;

    @Enumerated(EnumType.STRING)
    private StatutReserve statut = StatutReserve.OUVERTE;

    private LocalDate echeance;
    private Instant dateCreation = Instant.now();
    private Instant dateLevee;
    private Instant dateValidation;

    @OneToMany(mappedBy = "reserve", cascade = CascadeType.ALL, orphanRemoval = true)
    @OrderBy("date ASC")
    private List<HistoriqueReserve> historique = new ArrayList<>();

    @OneToMany(mappedBy = "reserve", cascade = CascadeType.ALL, orphanRemoval = true)
    @OrderBy("dateAjout ASC")
    private List<Photo> photos = new ArrayList<>();

    public boolean estEnRetard() {
        return echeance != null && !statut.estSoldee() && echeance.isBefore(LocalDate.now());
    }
}
