package fr.amo.reserves.domain;

import jakarta.persistence.*;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

import java.time.Instant;

/** Opération de synchronisation déjà traitée : rend l'envoi idempotent en cas de renvoi. */
@Entity
@Getter
@Setter
@NoArgsConstructor
public class OperationSynchro {
    /** UUID généré par le client pour cette opération. */
    @Id
    @Column(length = 36)
    private String id;
    private String statut;
    @Column(length = 2000)
    private String message;
    private String reserveUuid;
    private Instant date = Instant.now();
}
