package fr.amo.reserves.repository;

import fr.amo.reserves.domain.OperationSynchro;
import org.springframework.data.jpa.repository.JpaRepository;

public interface OperationSynchroRepository extends JpaRepository<OperationSynchro, String> {
}
