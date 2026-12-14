package fr.amo.reserves.domain;

import jakarta.persistence.*;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

import java.time.Instant;

@Entity
@Getter
@Setter
@NoArgsConstructor
public class HistoriqueReserve {
    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @ManyToOne(optional = false, fetch = FetchType.LAZY)
    private Reserve reserve;

    private Instant date = Instant.now();

    @Enumerated(EnumType.STRING)
    private StatutReserve statutAvant;

    @Enumerated(EnumType.STRING)
    private StatutReserve statutApres;

    private String auteur;

    @Column(length = 2000)
    private String commentaire;
}
