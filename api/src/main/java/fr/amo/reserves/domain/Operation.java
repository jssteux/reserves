package fr.amo.reserves.domain;

import jakarta.persistence.*;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

import java.time.LocalDate;

/** Opération / programme immobilier suivi par l'AMO. */
@Entity
@Getter
@Setter
@NoArgsConstructor
public class Operation {
    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(nullable = false)
    private String nom;

    private String adresse;
    private String maitreOuvrage;
    private LocalDate dateReception;

    /** Fin de la garantie de parfait achèvement : un an après la réception. */
    public LocalDate getFinGpa() {
        return dateReception == null ? null : dateReception.plusYears(1);
    }
}
