package fr.amo.reserves.repository;

import fr.amo.reserves.domain.Lot;
import org.springframework.data.jpa.repository.EntityGraph;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;

public interface LotRepository extends JpaRepository<Lot, Long> {
    @EntityGraph(attributePaths = "entreprise")
    List<Lot> findByOperationIdOrderByNumeroAsc(Long operationId);
}
