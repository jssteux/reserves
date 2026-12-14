package fr.amo.reserves.domain;

import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

import java.time.Instant;

/** Trace d'une réserve supprimée, pour que les clients hors ligne la retirent aussi. */
@Entity
@Getter
@Setter
@NoArgsConstructor
public class Suppression {
    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;
    private Long operationId;
    private String reserveUuid;
    private Instant date = Instant.now();
}
