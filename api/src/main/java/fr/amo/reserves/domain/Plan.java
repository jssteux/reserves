package fr.amo.reserves.domain;

import jakarta.persistence.*;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

import java.time.Instant;

/** Plan (image) d'un niveau ou d'un bâtiment, sur lequel on positionne les réserves. */
@Entity
@Getter
@Setter
@NoArgsConstructor
public class Plan {
    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @ManyToOne(optional = false, fetch = FetchType.LAZY)
    private Operation operation;

    @Column(nullable = false)
    private String nom;

    private String batiment;
    private String niveau;

    private String contentType;
    /** Dimensions en pixels, pour que le client conserve les proportions. */
    private int largeur;
    private int hauteur;
    private Instant dateAjout = Instant.now();

    @Lob
    @Basic(fetch = FetchType.LAZY)
    @Column(nullable = false)
    private byte[] contenu;
}
