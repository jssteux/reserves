package fr.amo.reserves.repository;

import fr.amo.reserves.domain.PvReception;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;

public interface PvReceptionRepository extends JpaRepository<PvReception, Long> {
    List<PvReception> findByOperationIdOrderByDateReceptionDesc(Long operationId);
}
