package fr.amo.reserves.repository;

import fr.amo.reserves.domain.Suppression;
import org.springframework.data.jpa.repository.JpaRepository;

import java.time.Instant;
import java.util.List;

public interface SuppressionRepository extends JpaRepository<Suppression, Long> {
    List<Suppression> findByOperationIdAndDateAfter(Long operationId, Instant depuis);
}
