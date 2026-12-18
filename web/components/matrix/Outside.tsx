import Link from "next/link";
import { redirect } from "next/navigation";
import type { ReactNode } from "react";
import { PageHead } from "@/components/PageHead";
import type { Matrix, MatrixData } from "@/lib/matrix";

/**
 * What a page of the matrix shows someone it is not for, or the matrix itself.
 * A visitor is sent to sign in; someone who has not joined is told why there
 * is nothing to read.
 */
export function outsideMatrix(matrix: Matrix, title: ReactNode): { page: ReactNode } | { matrix: MatrixData } {
  if (matrix.state === "signed-out") redirect("/sign-in");
  if (matrix.state === "no-record") redirect("/profile");
  if (matrix.state === "no-database") {
    return { page: <PageHead picture="operations" slim title={title} lead="This site is not connected to the fleet's database yet." /> };
  }
  if (matrix.state === "outside") {
    return {
      page: (
        <PageHead picture="operations" slim title={title} lead="Who does what on an operation is for the serving fleet. You will see it once your application has been accepted.">
          <p className="actions">
            <Link className="button button-quiet" href="/profile">
              Your record
            </Link>
          </p>
        </PageHead>
      ),
    };
  }
  return { matrix };
}
