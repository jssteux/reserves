package fr.amo.reserves.domain;

import jakarta.persistence.Embeddable;
import lombok.AllArgsConstructor;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

import java.util.stream.Collectors;
import java.util.stream.Stream;

@Embeddable
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
public class Localisation {
    private String batiment;
    private String niveau;
    /** Logement, local ou partie commune. */
    private String local;
    private String piece;

    public String libelle() {
        return Stream.of(batiment, niveau, local, piece)
                .filter(s -> s != null && !s.isBlank())
                .collect(Collectors.joining(" / "));
    }
}
