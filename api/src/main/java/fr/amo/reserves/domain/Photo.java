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

    @Column(unique = true, length = 36)
    private String uuid = java.util.UUID.randomUUID().toString();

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

    /** Vignette (320 px) pour les listes et le téléchargement hors ligne. */
    @Lob
    @Basic(fetch = FetchType.LAZY)
    private byte[] vignette;

    /** Taille moyenne (1024 px) pour l'affichage et le PV. */
    @Lob
    @Basic(fetch = FetchType.LAZY)
    private byte[] moyen;
}
