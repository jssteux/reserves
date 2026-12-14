package fr.amo.reserves.repository;

import fr.amo.reserves.domain.Plan;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;

public interface PlanRepository extends JpaRepository<Plan, Long> {
    List<Plan> findByOperationIdOrderByBatimentAscNiveauAscNomAsc(Long operationId);
}
