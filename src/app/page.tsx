import { getQueryClient, trpc } from "@/trpc/server";
import { dehydrate, HydrationBoundary } from "@tanstack/react-query";
import { Client } from "./client";
import { Suspense } from "react";

const Page = async () => {
  const queryClient = getQueryClient();
    void queryClient.prefetchQuery(trpc.createAI.queryOptions({ text: "Marks, Server!" })); 


  return (
    <HydrationBoundary state={dehydrate(queryClient)}>
      <Suspense fallback={<div>Loading...</div>}>
        <Client />
      </Suspense>
      {/* This is where you can add more components that need to be hydrated */}
      {/* For example, you can add a footer or other components here */}
      {/* <Footer /> */}
      {/* You can also add more HydrationBoundary components if needed */}
      {/* <AnotherComponent /> */}
      {/* This will ensure that all components inside this boundary are hydrated */}
      {/* You can also add more HydrationBoundary components if needed */}
      {/* <AnotherHydrationBoundary /> */}
      {/* This will ensure that all components inside this boundary are hydrated */}
    </HydrationBoundary>
  );
}

export default Page;