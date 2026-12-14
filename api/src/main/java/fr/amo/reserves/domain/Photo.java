package fr.amo.reserves.domain;

import jakarta.persistence.*;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

import java.time.Instant;

/** Photo jointe à une réserve. Stockée en base pour le prototype. */
@Entity
@Getter
@Setter
@NoArgsConstructor
public class Photo {
    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @ManyToOne(optional = false, fetch = FetchType.LAZY)
    private Reserve reserve;

    private String nomFichier;
    private String contentType;
    private Instant dateAjout = Instant.now();

    /** Prise lors de la constatation ou lors de la levée. */
    private boolean preuveLevee;

    @Lob
    @Basic(fetch = FetchType.LAZY)
    @Column(nullable = false)
    private byte[] contenu;
}
